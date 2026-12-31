# Per-Host applications, dev toolchains, and Flatpak packages.
# Imported by ./default.nix so variables.nix stays focused on Host settings and services.
# All options default to false / empty so new Hosts start without extra clutter.
{
  # config,
  # inputs,
  # pkgs,
  ...
}: {
  # Integrated app and toolchain modules (firewall ports, wrapper scripts, or dotfiles)
  # nixos = {
  #   toolchains.enable = true;
  #   apps = {
  #     vscode.enable = true;
  #     localsend.enable = true;
  #   };
  #   services.flatpak = {
  #     enable = true;
  #     packages = [
  #       "com.rustdesk.RustDesk"
  #     ];
  #   };
  # };

  # Standalone per-Host packages
  # home-manager.users.${config.nixos.user}.home.packages = with pkgs; [
  #   libreoffice
  #   obs-studio
  #   telegram-desktop
  #   google-antigravity-ide
  #   llm-agents.claude-code
  #   llm-agents.opencode
  #   llm-agents.gemini-cli
  #   inputs.custom-packages.packages.${pkgs.stdenv.hostPlatform.system}.t3code
  # ];
}
