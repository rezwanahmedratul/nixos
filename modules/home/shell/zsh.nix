{
  config,
  lib,
  pkgs,
  self,
  ...
}: let
  stateCfg = self.lib.state;
  oscScriptExpr = "${stateCfg.rootExpr}/${stateCfg.subdirs.generated}/osc-colors.sh";
in {
  programs.zsh = {
    enable = true;
    dotDir = "${config.xdg.configHome}/zsh";
    enableCompletion = true;
    autosuggestion.enable = true;
    syntaxHighlighting = {
      enable = true;
      highlighters = ["main" "brackets" "pattern" "regexp" "root" "line"];
    };
    historySubstringSearch.enable = true;

    history = {
      ignoreDups = true;
      ignoreAllDups = true;
      ignoreSpace = true;
      share = true;
      save = 10000;
      size = 10000;
    };

    oh-my-zsh = {
      enable = true;
      plugins = [
        "git"
        "fzf"
        "sudo"
        "history"
        "extract"
        "colored-man-pages"
        "command-not-found"
      ];
    };

    plugins = [
      {
        name = "powerlevel10k";
        src = pkgs.zsh-powerlevel10k;
        file = "share/zsh-powerlevel10k/powerlevel10k.zsh-theme";
      }
      {
        name = "powerlevel10k-config";
        src = lib.cleanSource ./p10k-config;
        file = "p10k.zsh";
      }
    ];

    initContent = ''
      # Replay Runtime Layer OSC terminal palette on interactive TTY startup.
      if [[ -o interactive ]] && [[ -t 1 ]]; then
        _nixos_osc="${oscScriptExpr}"
        if [ -f "$_nixos_osc" ]; then
          source "$_nixos_osc" >/dev/null 2>&1 || true
        fi
        unset _nixos_osc
      fi

      bindkey "\eh" backward-word
      bindkey "\ej" down-line-or-history
      bindkey "\ek" up-line-or-history
      bindkey "\el" forward-word
      bindkey '^[[F' end-of-line
      bindkey '^[[C' forward-char
      bindkey '^R' fzf-history-widget
    '';

    shellAliases = {
      ".." = "cd ..";
      "..." = "cd ../..";
      "...." = "cd ../../..";
      c = "clear";
      v = "nvim";
      sv = "sudo nvim";
      cat = "bat -pp";
      man = "batman";
      pbcopy = "wl-copy --type text/plain";
      pbpaste = "wl-paste";
    };

    sessionVariables = {
      EDITOR = "nvim";
      VISUAL = "nvim";
    };
  };
}
