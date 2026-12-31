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
      highlighters = ["main" "brackets"];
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
        "sudo"
        "history"
        "extract"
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

      # Avoid colliding with tmux Alt+h/j/k/l pane navigation inside tmux sessions.
      if [[ -z "''${TMUX:-}" ]]; then
        bindkey "\eh" backward-word
        bindkey "\ej" down-line-or-history
        bindkey "\ek" up-line-or-history
        bindkey "\el" forward-word
      fi

      zmodload -F zsh/terminfo p:terminfo 2>/dev/null || true
      [[ -n "''${terminfo[kend]:-}" ]] && bindkey "''${terminfo[kend]}" end-of-line
      [[ -n "''${terminfo[kcuf1]:-}" ]] && bindkey "''${terminfo[kcuf1]}" forward-char
    '';

    shellAliases = {
      ".." = "cd ..";
      "..." = "cd ../..";
      "...." = "cd ../../..";
      c = "clear";
      v = "nvim";
      sv = "sudoedit";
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
