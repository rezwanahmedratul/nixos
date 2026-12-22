{
  lib,
  pkgs,
  ...
}: let
  stateLib = import ../../../lib/state.nix {inherit lib;};
  backupFiles = [".config/mimeapps.list.backup"];
  backupFilesInit = lib.concatMapStringsSep " " (f: "\"${f}\"") backupFiles;

  nixcli = pkgs.writeShellApplication {
    name = "nixcli";
    runtimeInputs = with pkgs; [
      coreutils
      findutils
      git
      gnugrep
      gnused
      inxi
      nettools
      nh
      nix
      nix-output-monitor
      nvd
      pciutils
      systemd
      util-linux
    ];
    text = ''
      VERSION="1.0.0"
      REPO_DIR="''${NIXOS_DIR:-''${NH_FLAKE:-$HOME/nixos}}"
      BACKUP_FILES=(${backupFilesInit})
      NH_ARGS=()

      print_help() {
        cat <<EOF
      nixos CLI Utility (nixcli) -- version $VERSION

      Usage: nixcli [command] [options]

      Commands:
        cleanup                 - Clean up old system generations. Can specify a number to keep.
        diag                    - Create a system diagnostic report (~/diag.txt).
        list-gens               - List user and system generations.
        rebuild                 - Rebuild and switch the NixOS configuration.
        rebuild-boot            - Rebuild and set as boot default (activates on next restart).
        trim                    - Trim filesystems to improve SSD performance.
        update                  - Update the flake and rebuild the system.
        add-host [name] [prof]  - Copy hosts/default/ to hosts/<name>/ and configure profile.
        del-host [name]         - Remove an existing host configuration directory.
        help                    - Show this help message.

      Options for rebuild, rebuild-boot, and update:
        --dry, -n               - Show what would be done without doing it
        --ask, -a               - Ask for confirmation before proceeding
        --cores N               - Limit build to N cores (useful for VMs)
        --verbose, -v           - Show verbose output
        --no-nom                - Disable nix-output-monitor output
      EOF
      }

      verify_repo_and_host() {
        if [ ! -f "$REPO_DIR/flake.nix" ]; then
          echo "Error: flake.nix not found at $REPO_DIR" >&2
          echo "Set NIXOS_DIR or NH_FLAKE if your repository lives elsewhere." >&2
          exit 1
        fi

        local current_hostname
        current_hostname="$(hostname)"
        local host_dir="$REPO_DIR/hosts/$current_hostname"
        if [ ! -d "$host_dir" ] || [ ! -f "$host_dir/default.nix" ]; then
          echo "Error: Matching host not found at $host_dir" >&2
          echo "Hint: Run 'nixcli add-host $current_hostname' to create it from hosts/default/." >&2
          exit 1
        fi
      }

      handle_backups() {
        if [ ''${#BACKUP_FILES[@]} -eq 0 ]; then
          return
        fi

        local file_path full_path
        for file_path in "''${BACKUP_FILES[@]}"; do
          full_path="$HOME/$file_path"
          if [ -f "$full_path" ]; then
            echo "Removing stale backup file: $full_path"
            rm -f "$full_path"
          fi
        done
      }

      detect_gpu_profile() {
        local has_nvidia=false
        local has_intel=false
        local has_amd=false
        local has_vm=false

        if systemd-detect-virt -q; then
          echo "vm"
          return
        fi

        if command -v lspci >/dev/null 2>&1; then
          local line
          while IFS= read -r line; do
            if echo "$line" | grep -Eq '\[10de:'; then
              has_nvidia=true
            elif echo "$line" | grep -Eq '\[1002:'; then
              has_amd=true
            elif echo "$line" | grep -Eq '\[8086:'; then
              has_intel=true
            elif echo "$line" | grep -Eq '\[(1af4|15ad|80ee|1b36|1414|1234|1013):'; then
              has_vm=true
            elif echo "$line" | grep -qi 'nvidia'; then
              has_nvidia=true
            elif echo "$line" | grep -qi 'amd\|ati\|advanced micro devices'; then
              has_amd=true
            elif echo "$line" | grep -qi 'intel'; then
              has_intel=true
            elif echo "$line" | grep -qi 'virtio\|vmware\|virtualbox\|qxl\|hyper-v\|microsoft corporation\|parallels\|qemu\|bochs\|cirrus\|svga\|virtual'; then
              has_vm=true
            fi
          done < <(lspci -nn | grep -i 'vga\|3d\|display' || true)

          if $has_vm; then
            echo "vm"
          elif $has_nvidia && $has_intel; then
            echo "nvidia-laptop"
          elif $has_nvidia && $has_amd; then
            echo "amd-nvidia-hybrid"
          elif $has_nvidia; then
            echo "nvidia"
          elif $has_amd; then
            echo "amd"
          elif $has_intel; then
            echo "intel"
          fi
        else
          echo "Warning: lspci command not found. Cannot auto-detect GPU profile." >&2
        fi
      }

      valid_profile() {
        case "$1" in
          intel | amd | nvidia | nvidia-laptop | amd-nvidia-hybrid | vm) return 0 ;;
          *) return 1 ;;
        esac
      }

      parse_nh_args() {
        NH_ARGS=()
        local options_selected=()
        shift

        while [ "$#" -gt 0 ]; do
          case "$1" in
            --dry | -n)
              NH_ARGS+=(--dry)
              options_selected+=("dry run mode")
              shift
              ;;
            --ask | -a)
              NH_ARGS+=(--ask)
              options_selected+=("confirmation prompts enabled")
              shift
              ;;
            --cores)
              if [ "$#" -ge 2 ] && [[ "$2" =~ ^[0-9]+$ ]]; then
                NH_ARGS+=(-- --cores "$2")
                options_selected+=("limited to $2 CPU cores")
                shift 2
              else
                echo "Error: --cores requires a numeric argument" >&2
                exit 1
              fi
              ;;
            --verbose | -v)
              NH_ARGS+=(--verbose)
              options_selected+=("verbose output enabled")
              shift
              ;;
            --no-nom)
              NH_ARGS+=(--no-nom)
              options_selected+=("nix-output-monitor disabled")
              shift
              ;;
            --)
              shift
              NH_ARGS+=(-- "$@")
              options_selected+=("additional arguments: $*")
              break
              ;;
            -*)
              echo "Warning: Unknown flag '$1' - passing through to nh" >&2
              NH_ARGS+=("$1")
              options_selected+=("flag '$1' passed through")
              shift
              ;;
            *)
              echo "Error: Unexpected argument '$1'" >&2
              exit 1
              ;;
          esac
        done

        if [ ''${#options_selected[@]} -gt 0 ]; then
          echo "Options selected:"
          local option
          for option in "''${options_selected[@]}"; do
            echo "  * $option"
          done
          echo
        fi
      }

      set_var() {
        local file="$1"
        local key="$2"
        local val="$3"
        KEY="$key" VAL="$val" awk '
          BEGIN { key = ENVIRON["KEY"]; val = ENVIRON["VAL"] }
          $0 ~ "^[[:space:]]*" key "[[:space:]]*=" {
            match($0, /^[[:space:]]*/)
            indent = substr($0, RSTART, RLENGTH)
            print indent key " = " val ";"
            next
          }
          { print }
        ' "$file" > "$file.tmp"
        mv "$file.tmp" "$file"
      }

      if [ "$#" -eq 0 ]; then
        print_help
        exit 0
      fi

      case "$1" in
        cleanup)
          echo "Warning! This will remove old generations of your system."
          read -r -p "How many generations to keep (default: all)? " keep_count

          if [ -z "$keep_count" ]; then
            read -r -p "This will remove all but the current generation. Continue (y/N)? " -n 1 reply
            echo
            if [[ "$reply" =~ ^[Yy]$ ]]; then
              nh clean all -v
            else
              echo "Cleanup cancelled."
              exit 0
            fi
          else
            read -r -p "This will keep the last $keep_count generations. Continue (y/N)? " -n 1 reply
            echo
            if [[ "$reply" =~ ^[Yy]$ ]]; then
              nh clean all -k "$keep_count" -v
            else
              echo "Cleanup cancelled."
              exit 0
            fi
          fi

          log_dir="${stateLib.rootExpr}/${stateLib.subdirs.cleanupLogs}"
          mkdir -p "$log_dir"
          log_file="$log_dir/nixcli-cleanup-$(date +%Y-%m-%d_%H-%M-%S).log"
          echo "Cleanup completed at $(date -Iseconds)" >> "$log_file"
          find "$log_dir" -type f -mtime +3 -name "*.log" -delete >> "$log_file" 2>&1 || true
          echo "Cleanup logged to $log_file"
          ;;
        diag)
          echo "Generating system diagnostic report..."
          inxi --full > "$HOME/diag.txt"
          echo "Diagnostic report saved to $HOME/diag.txt"
          ;;
        help | -h | --help)
          print_help
          ;;
        list-gens)
          echo "--- User Generations ---"
          nix-env --list-generations || echo "Could not list user generations."
          echo ""
          echo "--- System Generations ---"
          nix profile history --profile /nix/var/nix/profiles/system || echo "Could not list system generations."
          ;;
        rebuild)
          verify_repo_and_host
          handle_backups
          parse_nh_args "$@"

          current_hostname="$(hostname)"
          echo "Starting NixOS rebuild for host: $current_hostname"
          if nh os switch "$REPO_DIR" --diff always --hostname "$current_hostname" "''${NH_ARGS[@]}"; then
            echo "Rebuild finished successfully"
          else
            echo "Rebuild failed" >&2
            exit 1
          fi
          ;;
        rebuild-boot)
          verify_repo_and_host
          handle_backups
          parse_nh_args "$@"

          current_hostname="$(hostname)"
          echo "Starting NixOS rebuild (boot) for host: $current_hostname"
          echo "Note: Configuration will be activated on next reboot"
          if nh os boot "$REPO_DIR" --diff always --hostname "$current_hostname" "''${NH_ARGS[@]}"; then
            echo "Rebuild-boot finished successfully"
            echo "New configuration set as boot default - restart to activate"
          else
            echo "Rebuild-boot failed" >&2
            exit 1
          fi
          ;;
        trim)
          echo "Running 'sudo fstrim -v /' may take a few minutes and impact system performance."
          read -r -p "Run fstrim now? (y/N): " -n 1 reply
          echo
          if [[ "$reply" =~ ^[Yy]$ ]]; then
            sudo fstrim -v /
            echo "fstrim complete."
          else
            echo "Trim operation cancelled."
          fi
          ;;
        update)
          verify_repo_and_host
          handle_backups
          parse_nh_args "$@"

          current_hostname="$(hostname)"
          echo "Updating flake and rebuilding system for host: $current_hostname"
          if nh os switch "$REPO_DIR" --diff always --hostname "$current_hostname" --update "''${NH_ARGS[@]}"; then
            echo "Update and rebuild finished successfully"
          else
            echo "Update and rebuild failed" >&2
            exit 1
          fi
          ;;
        add-host)
          new_host="''${2:-}"
          profile_arg="''${3:-}"

          if [ -z "$new_host" ]; then
            read -r -p "Enter the new hostname: " new_host
          fi
          if [ -z "$new_host" ] || [ "$new_host" = "default" ]; then
            echo "Error: Invalid hostname '$new_host'." >&2
            exit 1
          fi

          host_dir="$REPO_DIR/hosts/$new_host"
          if [ -d "$host_dir" ]; then
            echo "Error: Host '$new_host' already exists at $host_dir." >&2
            exit 1
          fi

          echo "Copying hosts/default/ to $host_dir..."
          mkdir -p "$host_dir"
          cp -a "$REPO_DIR/hosts/default/." "$host_dir/"

          detected_profile=""
          if [ -n "$profile_arg" ] && valid_profile "$profile_arg"; then
            detected_profile="$profile_arg"
          else
            echo "Detecting GPU profile..."
            detected_profile="$(detect_gpu_profile)"
            if [ -n "$detected_profile" ]; then
              echo "Detected GPU profile: $detected_profile"
              read -r -p "Is this correct? (Y/n): " -n 1 reply
              echo
              if [[ "$reply" =~ ^[Nn]$ ]]; then
                detected_profile=""
              fi
            fi

            while [ -z "$detected_profile" ] || ! valid_profile "$detected_profile"; do
              read -r -p "Enter profile (intel, amd, nvidia, nvidia-laptop, amd-nvidia-hybrid, vm): " detected_profile
              if ! valid_profile "$detected_profile"; then
                echo "Invalid profile: $detected_profile"
                detected_profile=""
              fi
            done
          fi

          echo "Setting profile to '$detected_profile'..."
          sed -i -E "s|\.\./\.\./profiles/[A-Za-z0-9-]+|../../profiles/$detected_profile|" "$host_dir/default.nix"

          if [ -f "$host_dir/variables.nix" ]; then
            escaped_host="''${new_host//\\/\\\\}"
            escaped_host="''${escaped_host//\"/\\\"}"
            set_var "$host_dir/variables.nix" "host" "\"$escaped_host\""
          fi

          read -r -p "Generate new hardware.nix? (y/N): " -n 1 reply
          echo
          if [[ "$reply" =~ ^[Yy]$ ]]; then
            echo "Generating hardware.nix..."
            # Redirect intentionally runs as the current user so hardware.nix stays user-owned.
            # shellcheck disable=SC2024
            sudo nixos-generate-config --show-hardware-config > "$host_dir/hardware.nix"
            echo "hardware.nix generated."
          fi

          echo "Staging hosts/$new_host in git..."
          git -C "$REPO_DIR" add "hosts/$new_host"
          echo "Host '$new_host' added with profile '$detected_profile'."
          ;;
        del-host)
          del_host="''${2:-}"
          if [ -z "$del_host" ]; then
            read -r -p "Enter the hostname to delete: " del_host
          fi
          if [ -z "$del_host" ] || [ "$del_host" = "default" ]; then
            echo "Error: Refusing to delete '$del_host'." >&2
            exit 1
          fi

          host_dir="$REPO_DIR/hosts/$del_host"
          if [ ! -d "$host_dir" ]; then
            echo "Error: Host '$del_host' does not exist at $host_dir." >&2
            exit 1
          fi

          read -r -p "Are you sure you want to delete host '$del_host'? (y/N): " -n 1 reply
          echo
          if [[ "$reply" =~ ^[Yy]$ ]]; then
            echo "Deleting $host_dir..."
            rm -rf "$host_dir"
            git -C "$REPO_DIR" add -u "hosts/$del_host" 2>/dev/null || true
            echo "Host '$del_host' removed."
          else
            echo "Deletion cancelled."
          fi
          ;;
        *)
          echo "Error: Unknown command '$1'" >&2
          echo
          print_help
          exit 1
          ;;
      esac
    '';
  };
in {
  home.packages = [nixcli];
}
