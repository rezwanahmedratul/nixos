{
  config,
  pkgs,
  self,
  ...
}: let
  tmuxColors = self.lib.state.generatedPath config.xdg.stateHome "tmux-colors.conf";
in {
  programs.tmux = {
    enable = true;
    mouse = true;
    shell = "${pkgs.zsh}/bin/zsh";
    prefix = "C-a";
    terminal = "tmux-256color";
    escapeTime = 10;
    focusEvents = true;
    keyMode = "vi";
    baseIndex = 1;
    clock24 = false;

    extraConfig = ''
      set-option -g status-position top
      set -ga terminal-overrides ",*:RGB"
      set -as terminal-features ",*:usstyle"
      set -as terminal-overrides ',*:Smulx=\E[4::%p1%dm'
      set -as terminal-overrides ',*:Setulc=\E[58::2::%p1%{65536}%/%d::%p1%{256}%/%{255}%&%d::%p1%{255}%&%d%;m'
      set-option -g history-limit 10000
      set -g renumber-windows on
      set -g set-clipboard on
      set -gq allow-passthrough on
      setw -g pane-base-index 1

      unbind C-b
      bind-key C-a send-prefix
      unbind %
      unbind '"'

      bind-key h select-pane -L
      bind-key j select-pane -D
      bind-key k select-pane -U
      bind-key l select-pane -R

      bind -n M-h select-pane -L
      bind -n M-j select-pane -D
      bind -n M-k select-pane -U
      bind -n M-l select-pane -R

      bind-key -T copy-mode-vi v send-keys -X begin-selection
      bind-key -T copy-mode-vi C-v send-keys -X rectangle-toggle
      bind-key -T copy-mode-vi y send-keys -X copy-selection-and-cancel
      unbind -T copy-mode-vi MouseDragEnd1Pane

      bind-key "|" split-window -h -c "#{pane_current_path}"
      bind-key "\\" split-window -fh -c "#{pane_current_path}"
      bind-key "-" split-window -v -c "#{pane_current_path}"
      bind-key "_" split-window -fv -c "#{pane_current_path}"

      bind -r C-j resize-pane -D 5
      bind -r C-k resize-pane -U 5
      bind -r C-h resize-pane -L 5
      bind -r C-l resize-pane -R 5

      bind-key c new-window -c "#{pane_current_path}"
      bind-key n next-window
      bind-key p previous-window
      bind-key x kill-pane
      bind m resize-pane -Z

      unbind r
      bind r source-file "${config.xdg.configHome}/tmux/tmux.conf"

      bind C-y display-popup -d "#{pane_current_path}" -w 80% -h 80% -E "lazygit"
      bind C-r display-popup -d "#{pane_current_path}" -w 90% -h 90% -E "yazi"

      set -g status-justify "left"
      set -g status-left-length "100"
      set -g status-right-length "100"
      set -g status-left ""
      set -g status-right " #S · #W "
      setw -g window-status-format " #I:#W "
      setw -g window-status-current-format " #I:#W "

      source-file -q "${tmuxColors}"
    '';
  };
}
