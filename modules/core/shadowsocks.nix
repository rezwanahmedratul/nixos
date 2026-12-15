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

    SECRET_FILE=${lib.escapeShellArg config.sops.secrets.shadowsocks.path}

    if [ ! -r "$SECRET_FILE" ]; then
      echo "Shadowsocks secret file not readable at $SECRET_FILE" >&2
      exit 1
    fi

    # Support either a single sslocal JSON config or a server-map JSON object.
    if ${pkgs.jq}/bin/jq -e 'has("local_port") or has("locals")' "$SECRET_FILE" >/dev/null 2>&1; then
      exec ${pkgs.shadowsocks-rust}/bin/sslocal -c "$SECRET_FILE"
    fi

    pids=()
    cleanup() {
      for pid in "''${pids[@]}"; do
        kill "$pid" 2>/dev/null || true
      done
      wait || true
    }
    trap cleanup EXIT INT TERM

    idx=0
    while IFS=$'\t' read -r name server password port local_port method; do
      [ -n "$server" ] && [ -n "$password" ] || {
        echo "Skipping invalid Shadowsocks entry: $name" >&2
        continue
      }
      lp="''${local_port:-$((1081 + idx))}"
      ${pkgs.shadowsocks-rust}/bin/sslocal \
        -b "127.0.0.1:$lp" \
        -s "$server:$port" \
        -m "$method" \
        -U \
        -k "$password" &
      pids+=("$!")
      idx=$((idx + 1))
    done < <(
      ${pkgs.jq}/bin/jq -r '
        . as $root
        | to_entries
        | map(select(.key != "password" and (.value | type == "object" or type == "string")))
        | .[]
        | [
            .key,
            (if (.value | type) == "object" then (.value.server // "") else .value end),
            (if (.value | type) == "object" then (.value.password // $root.password // "") else ($root.password // "") end),
            (if (.value | type) == "object" then ((.value.port // 12348) | tostring) else "12348" end),
            (if (.value | type) == "object" and (.value | has("local_port")) then (.value.local_port | tostring) else "" end),
            (if (.value | type) == "object" then (.value.method // "chacha20-ietf-poly1305") else "chacha20-ietf-poly1305" end)
          ]
        | @tsv
      ' "$SECRET_FILE"
    )

    if [ "''${#pids[@]}" -eq 0 ]; then
      echo "No valid Shadowsocks servers found in $SECRET_FILE" >&2
      exit 1
    fi

    wait -n "''${pids[@]}"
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
        Restart = "on-failure";
        RestartSec = 5;
      };
    };
  };
}
