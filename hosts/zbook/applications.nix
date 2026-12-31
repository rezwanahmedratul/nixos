# Per-Host applications, dev toolchains, and Flatpak packages for zbook.
# Imported by ./default.nix.
{
  config,
  inputs,
  pkgs,
  ...
}: {
  nixos = {
    toolchains.enable = true;
    apps = {
      vscode.enable = true;
      localsend.enable = true;
    };
    services.flatpak = {
      enable = true;
      packages = [
        "com.rustdesk.RustDesk"
      ];
    };
  };

  home-manager.users.${config.nixos.user}.home.packages =
    (with pkgs; [
      android-tools
      freerdp
      google-antigravity-ide
      kdePackages.krdc
      kdePackages.okular
      libreoffice
      pangolin-cli
      telegram-desktop
    ])
    ++ [
      inputs.custom-packages.packages.${pkgs.stdenv.hostPlatform.system}.ab-download-manager
      inputs.custom-packages.packages.${pkgs.stdenv.hostPlatform.system}.altersend
      inputs.custom-packages.packages.${pkgs.stdenv.hostPlatform.system}.t3code
    ];
}
