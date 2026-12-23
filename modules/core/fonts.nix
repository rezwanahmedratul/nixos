{
  config,
  lib,
  pkgs,
  ...
}: {
  fonts = {
    packages =
      (with pkgs; [
        dejavu_fonts
        fira-code
        font-awesome
        inter
        jetbrains-mono
        liberation_ttf
        maple-mono.NF
        material-icons
        material-symbols
        nerd-fonts.fira-mono
        nerd-fonts.jetbrains-mono
        nerd-fonts.ubuntu
        noto-fonts
        noto-fonts-cjk-sans
        noto-fonts-color-emoji
        redhat-official-fonts
      ])
      ++ lib.optional (config.nixos.shellStyle == "lucid" && config.nixos.lucid.font == "Google Sans Flex") pkgs.google-sans-flex;

    fontconfig = {
      enable = true;
      cache32Bit = true;
      defaultFonts = {
        sansSerif = [
          "RedHatDisplay"
          "Noto Sans"
          "Noto Sans Bengali"
        ];
        serif = ["Noto Serif"];
        monospace = [
          "JetBrainsMono Nerd Font"
          "Noto Sans Mono"
        ];
        emoji = ["Noto Color Emoji"];
      };
    };
  };
}
