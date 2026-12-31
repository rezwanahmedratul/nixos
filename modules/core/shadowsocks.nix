{
  config,
  options,
  lib,
  pkgs,
  ...
}: let
  cfg = config.nixos.services.shadowsocks;
  hasSecretSource = cfg.sopsFile != null || options.sops.defaultSopsFile.isDefined;

  shadowsocksRunner = pkgs.writeShellScript "shadowsocks-run" ''
    set -euo pipefail

    # Prefer the systemd LoadCredential copy when running as DynamicUser,
    # falling back to sops.secrets.shadowsocks.path if invoked directly.
    SECRET_FILE="''${CREDENTIALS_DIRECTORY:-}/shadowsocks"
    if [ -z "''${CREDENTIALS_DIRECTORY:-}" ] || [ ! -r "$SECRET_FILE" ]; then
      SECRET_FILE=${lib.escapeShellArg config.sops.secrets.shadowsocks.path}
    fi

    if [ ! -r "$SECRET_FILE" ]; then
      echo "Shadowsocks secret file not readable at $SECRET_FILE" >&2
      exit 1
    fi

    RUNTIME_DIR="''${RUNTIME_DIRECTORY:-/run/shadowsocks}"
    mkdir -p "$RUNTIME_DIR"
    chmod 0700 "$RUNTIME_DIR"

    # Support either a single sslocal JSON config or a server-map JSON object.
    if ${pkgs.jq}/bin/jq -e 'has("local_port") or has("locals")' "$SECRET_FILE" >/dev/null 2>&1; then
      exec ${pkgs.shadowsocks-rust}/bin/sslocal -c "$SECRET_FILE"
    fi

    pids=()
    cfg_files=()
    cleanup() {
      for pid in "''${pids[@]}"; do
        kill "$pid" 2>/dev/null || true
      done
      wait || true
      for f in "''${cfg_files[@]}"; do
        rm -f -- "$f" 2>/dev/null || true
      done
    }
    trap cleanup EXIT INT TERM

    idx=0
    while IFS= read -r entry_json; do
      cfg_file="$RUNTIME_DIR/ss-$idx.json"
      (
        umask 077
        printf '%s\n' "$entry_json" > "$cfg_file"
      )
      cfg_files+=("$cfg_file")
      ${pkgs.shadowsocks-rust}/bin/sslocal -c "$cfg_file" &
      pids+=("$!")
      idx=$((idx + 1))
    done < <(
      ${pkgs.jq}/bin/jq -c '
        . as $root
        | to_entries
        | map(select(.key != "password" and (.value | type == "object" or type == "string")))
        | map({
            server: (if (.value | type) == "object" then (.value.server // "") else .value end),
            server_port: (if (.value | type) == "object" then ((.value.port // 12348) | tonumber) else 12348 end),
            local_address: "127.0.0.1",
            local_port: (if (.value | type) == "object" and (.value | has("local_port")) then (.value.local_port | tonumber) else null end),
            password: (if (.value | type) == "object" then (.value.password // $root.password // "") else ($root.password // "") end),
            method: (if (.value | type) == "object" then (.value.method // "chacha20-ietf-poly1305") else "chacha20-ietf-poly1305" end),
            mode: "tcp_and_udp"
          })
        | map(select((.server | length) > 0 and (.password | length) > 0))
        | to_entries
        | .[]
        | (.value + { local_port: (if .value.local_port != null then .value.local_port else (1081 + .key) end) })
      ' "$SECRET_FILE"
    )

    if [ "''${#pids[@]}" -eq 0 ]; then
      echo "No valid Shadowsocks servers found in $SECRET_FILE" >&2
      exit 1
    fi

    set +e
    wait -n "''${pids[@]}"
    rc=$?
    set -e
    echo "Shadowsocks child exited with status $rc; stopping all tunnels to trigger restart" >&2
    # Treat even a clean child exit as failure so Restart=on-failure brings all tunnels back.
    if [ "$rc" -eq 0 ]; then
      exit 1
    fi
    exit "$rc"
  '';
in {
  options.nixos.services.shadowsocks = {
    enable = lib.mkEnableOption "Shadowsocks client via sops-nix";

    sopsFile = lib.mkOption {
      type = lib.types.nullOr lib.types.path;
      default = null;
      description = "Optional path to a sops-encrypted Shadowsocks JSON/YAML secret file; falls back to sops.defaultSopsFile when null.";
    };
  };

  config = lib.mkIf cfg.enable {
    assertions = [
      {
        assertion = hasSecretSource;
        message = "nixos.services.shadowsocks.enable requires nixos.services.shadowsocks.sopsFile or sops.defaultSopsFile to be set.";
      }
    ];

    sops.secrets.shadowsocks = lib.mkIf hasSecretSource (
      {
        mode = "0400";
        restartUnits = ["shadowsocks.service"];
      }
      // lib.optionalAttrs (cfg.sopsFile != null) {
        sopsFile = cfg.sopsFile;
        format = lib.mkDefault "json";
        key = lib.mkDefault "";
      }
    );

    systemd.services.shadowsocks = lib.mkIf hasSecretSource {
      description = "Shadowsocks-rust client (sops-nix runtime secret)";
      after = ["network-online.target"];
      wants = ["network-online.target"];
      wantedBy = ["multi-user.target"];

      serviceConfig = {
        ExecStart = "${shadowsocksRunner}";
        DynamicUser = true;
        RuntimeDirectory = "shadowsocks";
        RuntimeDirectoryMode = "0700";
        LoadCredential = ["shadowsocks:${config.sops.secrets.shadowsocks.path}"];
        NoNewPrivileges = true;
        PrivateTmp = true;
        ProtectSystem = "strict";
        ProtectHome = true;
        Restart = "on-failure";
        RestartSec = 5;
      };
    };
  };
}
