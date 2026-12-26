-- Workspace rules (special workspace inset replacing deprecated dwindle.special_scale_factor)
hl.workspace_rule({
  workspace = "s[true]",
  gaps_out = 75,
})

-- Window rules (opaque 1.0 default; translucent terminals only)
hl.window_rule({
  name = "suppress-maximize",
  match = { class = ".*" },
  suppress_event = "maximize",
})

hl.window_rule({
  name = "fix-xwayland-drags",
  match = {
    class = "^$",
    title = "^$",
    xwayland = true,
    float = true,
    fullscreen = false,
    pin = false,
  },
  no_focus = true,
})

hl.window_rule({
  name = "idle-inhibit-fullscreen",
  match = { class = ".*" },
  idle_inhibit = "fullscreen",
})

hl.window_rule({
  name = "terminals-opacity",
  match = { class = "^(Alacritty|kitty|com\\.mitchellh\\.ghostty|foot)$" },
  opacity = "0.92 0.85",
})

hl.window_rule({
  name = "modals-float",
  match = { modal = true },
  float = true,
  center = true,
})

hl.window_rule({
  name = "polkit-auth",
  match = { title = "^(Authentication Required)$" },
  float = true,
  center = true,
  stay_focused = true,
})

hl.window_rule({
  name = "xdg-portal-gtk",
  match = { class = "^(xdg-desktop-portal-gtk)$" },
  float = true,
  center = true,
  size = "70% 70%",
})

hl.window_rule({
  name = "file-dialogs",
  match = { initial_title = "^(Open.*|Save.*|Choose.*|All Files)$" },
  float = true,
  center = true,
  size = "70% 65%",
})

hl.window_rule({
  name = "pip",
  match = { title = "^(Picture.?in.?[Pp]icture)$" },
  float = true,
  pin = true,
  keep_aspect_ratio = true,
  size = "600 338",
  move = "monitor_w-window_w-24 monitor_h*0.06",
  opacity = "1.0 1.0",
})

hl.window_rule({
  name = "satty",
  match = { class = "^(com\\.gabm\\.satty)$" },
  float = true,
  center = true,
  size = "80% 80%",
})

hl.window_rule({
  name = "pavucontrol",
  match = { class = "^(pavucontrol|org\\.pulseaudio\\.pavucontrol|com\\.saivert\\.pwvucontrol)$" },
  float = true,
  center = true,
  size = "875 600",
})

hl.window_rule({
  name = "calculator",
  match = { class = "^(org\\.gnome\\.Calculator)$" },
  float = true,
  center = true,
})

hl.window_rule({
  name = "steam-main",
  match = { class = "^([Ss]team)$", title = "^([Ss]team)$" },
  float = true,
  center = true,
  size = "1100 700",
  opacity = "1.0 1.0",
  idle_inhibit = "fullscreen",
})

hl.window_rule({
  name = "steam-dialogs",
  match = { class = "^([Ss]team)$", title = "negative:^([Ss]team)$" },
  float = true,
  opacity = "1.0 1.0",
})

hl.window_rule({
  name = "steam-games",
  match = { class = "^(steam_app\\d+|gamescope)$" },
  fullscreen = true,
  no_blur = true,
  idle_inhibit = "fullscreen",
})

hl.window_rule({
  name = "password-managers",
  match = { class = "^(1[pP]assword|[Bb]itwarden|[Kk]ee[Pp]ass[Xx][Cc])$" },
  no_screen_share = true,
  float = true,
  center = true,
})

hl.window_rule({
  name = "captive-portal",
  match = { class = "^(nixos-captive-portal|chrome-ping[.]omacom[.]io__.*)$" },
  float = true,
  center = true,
  size = "960 720",
})

-- Layer rules (Desktop Shell surfaces & slurp region selection)
hl.layer_rule({
  name = "slurp-no-anim",
  match = { namespace = "^(selection)$" },
  no_anim = true,
})

hl.layer_rule({
  name = "capture-no-anim",
  match = { namespace = "^(nixos-capture)$" },
  no_anim = true,
})

local nixos_blur_layers = {
  "quickshell",
  "nixos-bar",
  "nixos-media-controls",
  "nixos-control-center",
  "nixos-wifi",
  "nixos-bluetooth",
  "nixos-brightness",
  "nixos-audio",
  "nixos-power",
  "nixos-clock",
  "nixos-todo",
  "nixos-weather",
  "nixos-osk",
  "nixos-toasts",
  "nixos-osd",
  "nixos-launcher",
  "nixos-wallpaper",
  "nixos-overview",
  "nixos-keybinds",
  "nixos-session",
  "nixos-notifications",
  "notifications",
}

for _, ns in ipairs(nixos_blur_layers) do
  hl.layer_rule({
    name = ns .. "-blur",
    match = { namespace = "^(" .. ns .. ")$" },
    blur = true,
    ignore_alpha = 0.2,
  })
end
