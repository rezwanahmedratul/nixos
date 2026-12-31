# Per-Host `applications.nix` module for user apps, toolchains, and Flatpak

We will manage all per-**Host** application choices inside a dedicated NixOS module at `hosts/<name>/applications.nix` (imported directly by `hosts/<name>/default.nix`), rather than listing apps in `variables.nix` or installing personal tools unconditionally in `modules/home/`. Each `hosts/<name>/applications.nix` owns:

- Typed toggles for modules with real system or Home Manager integration (`nixos.toolchains.enable`, `nixos.apps.vscode.enable`, `nixos.apps.localsend.enable`).
- Flatpak configuration (`nixos.services.flatpak.enable` and `nixos.services.flatpak.packages`).
- A flat `home-manager.users.${config.nixos.user}.home.packages` list for standalone packages (Nixpkgs, `inputs.custom-packages`, `pkgs.llm-agents`, etc.).

`hosts/default/applications.nix` ships with all optional apps disabled and commented-out examples so new **Hosts** (and other people reusing this repository) start from a clean desktop baseline (Desktop Shell runtime dependencies plus basic utilities: `nautilus`, `file-roller`, `gnome-calculator`, `pavucontrol`, `qimgv`, and opt-in `kdeconnect-kde`). `variables.nix` remains scoped to **Host** identity, hardware/power/hibernation, Desktop Shell/Hyprland/theme settings, `defaultTerminal`, and system services (`nixos.services.*` except `flatpak`).

## Considered Options

- **Keep adding `*Enable` booleans to `variables.nix` and `modules/core/options.nix`**: Rejected because every new app on a single **Host** required touching `options.nix`, `host-context.nix`, `desktop.nix`, `hosts/default/`, and `hosts/<name>/`.
- **Split apps between `variables.nix` (integrated apps like `vscode`, `localsend`, `toolchains`) and `applications.nix` (plain packages)**: Rejected because splitting application choices across two files blurs where to look when auditing or copying what a **Host** installs.
- **Create reusable app bundle modules upfront (`dev.nix`, `remote-desktop.nix`, etc.)**: Rejected for now as premature abstraction while only one personal **Host** (`zbook`) is live; bundles can be extracted later if multiple **Hosts** duplicate the same package group.
