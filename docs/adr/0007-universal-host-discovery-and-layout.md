# Universal Host auto-discovery and installer-ready repository layout

We will auto-discover **Host** configurations in `flake.nix` from `./hosts/<name>/default.nix` while explicitly excluding the `hosts/default` template, and align NixOS **Modules** (`modules/core/`, `modules/drivers/`), `profiles/<name>/default.nix`, `install-nixos.sh`, and `nixcli` with the clean directory structure of `hosts/<hostname>/`. New machines run `./install-nixos.sh` or `nixcli add-host` to copy `hosts/default/` (`default.nix` and `variables.nix`), generate `hardware.nix`, and patch in the detected **Profile**, PRIME bus IDs, power backend, locale, and keyboard layout—never editing `flake.nix` or core modules.

## Considered Options

- **Keep an explicit **Host** allowlist in `flake.nix`**: Rejected because every newly installed **Host** would require installer `sed`/`awk` edits or manual changes to `flake.nix`.
- **Generate `default.nix` and `variables.nix` via installer heredocs**: Rejected because duplicating the template in `install-nixos.sh` causes drift whenever new options are added to `hosts/default/`. Copying `hosts/default/` and patching only the prompted fields keeps one source of truth shared by `install-nixos.sh` and `nixcli add-host`.
- **Profile-keyed `flake.nix` outputs (like ZaneyOS)**: Rejected per **ADR-0002** and **ADR-0005** because `nixosConfigurations.<hostname>` auto-discovery keeps multi-host repos zero-edit in `flake.nix` and preserves typed `nixos.*` option validation inside `modules/core/` and `modules/drivers/`.
