{
  config,
  lib,
  pkgs,
  ...
}: let
  enabled = config.desktop.host.apps.localsend.enable;

  localsendShare = pkgs.writeShellApplication {
    name = "nixos-localsend-share";
    runtimeInputs = [
      pkgs.bash
      pkgs.coreutils
      pkgs.gnugrep
      pkgs.libnotify
      pkgs.localsend
      pkgs.systemd
      pkgs.wl-clipboard
      pkgs.zenity
    ];
    text = ''
      # Share clipboard contents, selected file(s), or a folder via LocalSend.
      set -uo pipefail

      declare -a temp_files=()
      handed_off=0

      cleanup_temp_files() {
        if (( handed_off == 0 && ''${#temp_files[@]} > 0 )); then
          rm -f -- "''${temp_files[@]}"
        fi
      }
      trap cleanup_temp_files EXIT

      notify_error() {
        notify-send -u critical -a "LocalSend" -i localsend "LocalSend Share" "$1" >/dev/null 2>&1 || true
        echo "Error: $1" >&2
      }

      usage() {
        cat <<EOF
      Usage: nixos-localsend-share [menu|clipboard|file|folder] [path...]

      Subcommands:
        menu         Prompt to share clipboard, file(s), or a folder (default)
        clipboard    Send current Wayland clipboard (image, file URIs, or text)
        file [path]  Send specified file(s), or pick via dialog
        folder [dir] Send specified folder, or pick via dialog
      EOF
      }

      mode="''${1:-menu}"
      if (( $# > 0 )); then
        shift
      fi

      case "$mode" in
        -h | --help | help)
          usage
          exit 0
          ;;
        menu)
          choice="$(zenity --list \
            --title="LocalSend Quick Share" \
            --text="What would you like to send?" \
            --column="Action" --column="Description" \
            "clipboard" "Send current clipboard" \
            "file" "Select file(s) to send" \
            "folder" "Select a folder to send" \
            --hide-column=1 --print-column=1 2>/dev/null || true)"
          [[ -n "$choice" ]] || exit 0
          mode="$choice"
          ;;
      esac

      declare -a files=()

      resolve_existing_paths() {
        local p=""
        for p in "$@"; do
          if [[ ! -e "$p" ]]; then
            notify_error "Path does not exist: $p"
            exit 1
          fi
          if [[ "$p" != /* ]]; then
            p="$PWD/$p"
          fi
          files+=("$p")
        done
      }

      decode_uri_path() {
        local uri="$1"
        uri="''${uri//$'\r'/}"
        if [[ "$uri" == file://localhost/* ]]; then
          uri="''${uri#file://localhost}"
        elif [[ "$uri" == file://* ]]; then
          uri="''${uri#file://}"
        fi

        local out=""
        local rest="$uri"
        local prefix hex byte
        while [[ "$rest" =~ ^([^%]*)%([0-9A-Fa-f]{2})(.*)$ ]]; do
          prefix="''${BASH_REMATCH[1]}"
          hex="''${BASH_REMATCH[2]}"
          rest="''${BASH_REMATCH[3]}"
          printf -v byte '%b' "\\x$hex"
          out+="''${prefix}''${byte}"
        done
        printf '%s' "''${out}''${rest}"
      }

      case "$mode" in
        clipboard)
          types="$(wl-paste --list-types 2>/dev/null || true)"
          if grep -qx 'text/uri-list' <<<"$types"; then
            while IFS= read -r line; do
              [[ "$line" == file://* ]] || continue
              decoded="$(decode_uri_path "$line")"
              [[ -e "$decoded" ]] && files+=("$decoded")
            done < <(wl-paste --type text/uri-list 2>/dev/null || true)
          fi

          if (( ''${#files[@]} == 0 )) && grep -qx 'image/png' <<<"$types"; then
            tmp_file="$(mktemp --tmpdir="''${XDG_RUNTIME_DIR:-/tmp}" nixos-localsend-XXXXXX.png)"
            if wl-paste --type image/png >"$tmp_file" 2>/dev/null && [[ -s "$tmp_file" ]]; then
              files+=("$tmp_file")
              temp_files+=("$tmp_file")
            else
              rm -f "$tmp_file"
            fi
          fi

          if (( ''${#files[@]} == 0 )); then
            tmp_file="$(mktemp --tmpdir="''${XDG_RUNTIME_DIR:-/tmp}" nixos-localsend-XXXXXX.txt)"
            if wl-paste --no-newline >"$tmp_file" 2>/dev/null && [[ -s "$tmp_file" ]]; then
              files+=("$tmp_file")
              temp_files+=("$tmp_file")
            else
              rm -f "$tmp_file"
              notify_error "Clipboard is empty."
              exit 1
            fi
          fi
          ;;
        file)
          if (( $# > 0 )); then
            resolve_existing_paths "$@"
          else
            picked=""
            status=0
            picked="$(zenity --file-selection --title="Select file(s) to send" --multiple --separator=$'\n' 2>/dev/null)" || status=$?
            if (( status > 1 )); then
              notify_error "File chooser failed to open."
              exit 1
            fi
            [[ -n "$picked" ]] || exit 0
            while IFS= read -r line; do
              [[ -n "$line" ]] && files+=("$line")
            done <<<"$picked"
          fi
          ;;
        folder)
          if (( $# > 0 )); then
            resolve_existing_paths "$@"
          else
            picked=""
            status=0
            picked="$(zenity --file-selection --title="Select folder to send" --directory 2>/dev/null)" || status=$?
            if (( status > 1 )); then
              notify_error "Folder chooser failed to open."
              exit 1
            fi
            [[ -n "$picked" ]] || exit 0
            files+=("$picked")
          fi
          ;;
        *)
          usage >&2
          exit 1
          ;;
      esac

      (( ''${#files[@]} > 0 )) || exit 0

      localsend_bin="$(command -v localsend_app)"
      if (( ''${#temp_files[@]} > 0 )); then
        # shellcheck disable=SC2016
        if ! systemd-run --user --quiet --collect -- bash -c '
          set -euo pipefail
          n_tmp="$1"
          shift
          tmps=()
          for ((i = 0; i < n_tmp; i++)); do
            tmps+=("$1")
            shift
          done
          cleanup() {
            rm -f -- "''${tmps[@]}"
          }
          trap cleanup EXIT
          "$@"
        ' _ "''${#temp_files[@]}" "''${temp_files[@]}" "$localsend_bin" --headless send "''${files[@]}"; then
          notify_error "Failed to launch LocalSend."
          exit 1
        fi
        handed_off=1
      else
        if ! systemd-run --user --quiet --collect -- "$localsend_bin" --headless send "''${files[@]}"; then
          notify_error "Failed to launch LocalSend."
          exit 1
        fi
      fi
    '';
  };
in
  lib.mkIf enabled {
    home.packages = [localsendShare];

    xdg.desktopEntries.nixos-localsend-share = {
      name = "LocalSend Quick Share";
      genericName = "Local Network Share";
      comment = "Send clipboard, files, or folders via LocalSend";
      exec = "${localsendShare}/bin/nixos-localsend-share menu";
      icon = "localsend";
      terminal = false;
      type = "Application";
      categories = ["Network" "FileTransfer" "Utility"];
      actions = {
        clipboard = {
          name = "Send Clipboard";
          exec = "${localsendShare}/bin/nixos-localsend-share clipboard";
        };
        file = {
          name = "Send File(s)";
          exec = "${localsendShare}/bin/nixos-localsend-share file";
        };
        folder = {
          name = "Send Folder";
          exec = "${localsendShare}/bin/nixos-localsend-share folder";
        };
      };
    };
  }
