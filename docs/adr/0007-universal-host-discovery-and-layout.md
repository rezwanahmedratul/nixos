# Universal Host auto-discovery and installer-ready repository layout

We will auto-discover **Host** configurations in `flake.nix` from `./hosts/<name>/default.nix` while explicitly excluding the `hosts/default` template, and align NixOS **Modules** (`modules/core/`, `modules/drivers/`), `profiles/<name>/default.nix`, and `install-nixos.sh` with the clean directory structure of `example/nixos-test`. New machines run `./install-nixos.sh` (or copy `hosts/default/`) to generate a typed `hosts/<hostname>/default.nix` with detected **Profile**, PRIME bus IDs, power backend, locale, and keyboard layout—never editing `flake.nix` or core modules.

## Considered Options

- **Keep an explicit **Host** allowlist in `flake.nix`**: Rejected because every newly installed **Host** would require installer `sed`/`awk` edits or manual changes to `flake.nix`.
- **Adopt `example/nixos-test`'s `variables.nix`, profile-keyed `flake.nix`, and placeholder PRIME bus IDs**: Rejected per **ADR-0002** and **ADR-0005** because untyped variable bags, profile-keyed outputs, and inverted `PCI:1:0:0`/`PCI:0:2:0` defaults reintroduce silent misconfiguration; keeping `nixos.*` options co-located inside `modules/core/` and `modules/drivers/` preserves typed validation while matching the familiar layout.
