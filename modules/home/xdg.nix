{
  config,
  lib,
  pkgs,
  ...
}: let
  defaultTerm = config.desktop.host.terminal.default;
  termExe = lib.getExe pkgs.${defaultTerm};
in {
  xdg = {
    enable = true;
    mime.enable = true;

    mimeApps = {
      enable = true;
      defaultApplications = {
        # Default browser MIME handlers are managed by programs.zen-browser.setAsDefaultBrowser.

        "text/plain" = ["nvim.desktop"];
        "text/markdown" = ["nvim.desktop"];
        "application/json" = ["nvim.desktop"];
        "text/x-nix" = ["nvim.desktop"];
        "text/x-python" = ["nvim.desktop"];
        "application/toml" = ["nvim.desktop"];
        "application/yaml" = ["nvim.desktop"];

        "image/png" = ["qimgv.desktop"];
        "image/jpeg" = ["qimgv.desktop"];
        "image/jpg" = ["qimgv.desktop"];
        "image/gif" = ["qimgv.desktop"];
        "image/webp" = ["qimgv.desktop"];
        "image/bmp" = ["qimgv.desktop"];
        "image/tiff" = ["qimgv.desktop"];
        "image/avif" = ["qimgv.desktop"];
        "image/svg+xml" = ["qimgv.desktop"];

        "video/mp4" = ["mpv.desktop"];
        "video/x-matroska" = ["mpv.desktop"];
        "video/webm" = ["mpv.desktop"];
        "video/x-msvideo" = ["mpv.desktop"];
        "video/quicktime" = ["mpv.desktop"];

        "audio/mpeg" = ["mpv.desktop"];
        "audio/flac" = ["mpv.desktop"];
        "audio/x-wav" = ["mpv.desktop"];
        "audio/ogg" = ["mpv.desktop"];

        "application/zip" = ["org.gnome.FileRoller.desktop"];
        "application/x-7z-compressed" = ["org.gnome.FileRoller.desktop"];
        "application/x-rar" = ["org.gnome.FileRoller.desktop"];
        "application/x-rar-compressed" = ["org.gnome.FileRoller.desktop"];
        "application/x-tar" = ["org.gnome.FileRoller.desktop"];
        "application/gzip" = ["org.gnome.FileRoller.desktop"];
        "application/x-xz" = ["org.gnome.FileRoller.desktop"];

        "inode/directory" = ["org.gnome.Nautilus.desktop"];
      };
    };

    desktopEntries.nvim = {
      name = "Neovim";
      genericName = "Text Editor";
      comment = "Edit text files in Neovim";
      icon = "nvim";
      exec = "${termExe} -e nvim %F";
      terminal = false;
      mimeType = [
        "text/plain"
        "text/english"
        "text/markdown"
        "text/x-makefile"
        "text/x-c++"
        "text/x-c"
        "text/x-nix"
        "text/x-python"
        "application/json"
        "application/toml"
        "application/yaml"
        "application/x-shellscript"
      ];
      categories = [
        "Utility"
        "TextEditor"
      ];
    };
  };
}
