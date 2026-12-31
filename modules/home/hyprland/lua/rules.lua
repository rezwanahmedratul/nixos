-- Workspace rules (special workspace inset replacing deprecated dwindle.special_scale_factor)
hl.workspace_rule({
  workspace = "s[true]",
  gaps_out = 75,
})

-- Smart gaps / single-window polish: maximize real estate when only 1 tiled window is visible.
hl.workspace_rule({ workspace = "w[tv1]", gaps_out = 0, gaps_in = 0 })
hl.workspace_rule({ workspace = "f[1]", gaps_out = 0, gaps_in = 0 })
hl.window_rule({
  name = "no-gaps-wtv1",
  match = { float = false, workspace = "w[tv1]" },
  border_size = 0,
  rounding = 0,
})
hl.window_rule({
  name = "no-gaps-f1",
  match = { float = false, workspace = "f[1]" },
  border_size = 0,
  rounding = 0,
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

-- App tags for rules and native Steam game detection (browsers/terminals inherit SteamGameId).
hl.window_rule({
  name = "chromium-browser-tag",
  match = { class = "^((google-)?[cC]hrom(e|ium)|[bB]rave-(browser|origin)|[mM]icrosoft-edge|Vivaldi-stable|helium)$" },
  tag = "+chromium-based-browser",
})

hl.window_rule({
  name = "firefox-browser-tag",
  match = { class = "^(.*[fF]irefox.*|zen(-beta|-alpha|-browser)?|librewolf)$" },
  tag = "+firefox-based-browser",
})

hl.window_rule({
  name = "terminal-tag",
  match = { class = "^(Alacritty|kitty|com\\.mitchellh\\.ghostty|foot)$" },
  tag = "+terminal",
})

hl.window_rule({
  name = "terminals-opacity",
  match = { class = "^(Alacritty|kitty|com\\.mitchellh\\.ghostty|foot)$" },
  opacity = "0.92 0.85",
})

-- Per-terminal touchpad scroll tuning (matching Omarchy defaults).
local function terminal_scroll(name, class_pat, title_pat, factor)
  hl.window_rule({
    name = name .. "-scroll",
    match = { class = class_pat },
    scroll_touchpad = factor,
  })
  hl.window_rule({
    name = name .. "-tui-scroll",
    match = { class = "^(org\\.nixos\\..*|TUI\\..*)$", initial_title = title_pat },
    scroll_touchpad = factor,
  })
end

terminal_scroll("alacritty-kitty", "^(Alacritty|kitty)$", "^(Alacritty|kitty)$", 1.5)
terminal_scroll("foot", "^foot$", "^foot$", 1.5)
terminal_scroll("ghostty", "^com\\.mitchellh\\.ghostty$", "^Ghostty$", 0.2)

hl.window_rule({
  name = "jetbrains",
  match = { class = "^(jetbrains-.*)$" },
  no_follow_mouse = true,
})

hl.window_rule({
  name = "browser-sharing-indicator",
  match = { title = "^.+ is sharing (your screen|a window|a tab)\\.?$" },
  workspace = "special silent",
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
  name = "polkit-agent",
  match = { class = "^(hyprpolkitagent)$" },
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
  match = { initial_title = "^((Open|Save|Choose|Select)( (File|Files|Folder|Directory|Image|Document|As|Location))?|File Upload|All Files)$" },
  float = true,
  center = true,
  size = "70% 65%",
})

-- Localized picture-in-picture overlays (Chromium IDS_PICTURE_IN_PICTURE_TITLE_TEXT
-- and Firefox pictureinpicture-player-title).
local pip_titles = {
  "Picture.?in.?[Pp]icture",
  "Aslaɣ n uvidyu",
  "Attēls attēlā",
  "Attēls-attēlā",
  "Beeld-in-Beeld",
  "Bideoa beste leiho batean",
  "Bild im Bild",
  "Bild-i-bild",
  "Bild-im-Bild",
  "Bilde i bilde",
  "Bilde-i-bilde",
  "Billede-i-billede",
  "Dealbh am broinn deilbh",
  "Ecrã no ecrã",
  "Figurë brenda figurës",
  "Gambar dalam gambar",
  "Gambar-dalam-Gambar",
  "Görüntü içinde görüntü",
  "Hình trong hình",
  "Imachen sobre imachen",
  "Imagen en imagen",
  "Imagine în imagine",
  "Imagine-in-imagine",
  "Imatge sobre imatge",
  "Imaxe en imaxe",
  "Imaxe sobre imaxe",
  "Immàgine-subra-immàgine",
  "Incrustation d'image",
  "Incrustation vidéo",
  "Inkrustita video",
  "Integreret billede",
  "Isithombe-esithombeni",
  "Kuva kuvassa",
  "Kép a képben",
  "Llun mewn llun",
  "Llun-mewn-Llun",
  "Maletg-en-maletg",
  "Mmàggini-nnâ-Mmàggini",
  "Mode\u{00A0}PIP \\(Picture-in-Picture\\)",
  "Mynd í mynd",
  "Mynd-í-mynd",
  "Obraz v obraze",
  "Obraz v\u{00A0}obraze",
  "Obraz w\u{00A0}obrazie",
  "Pantaila txiki gainjarria",
  "Pantalla en pantalla",
  "Pantalla superposta",
  "Pencere içinde pencere",
  "Picha ndani ya picha",
  "Pictiúr i bPictiúr",
  "Pictur-in-Pictur",
  "Pilt pildis",
  "Pilt-pildis",
  "PIP 모드",
  "Prent-in-prent",
  "Sa ni'io' Riña sa ni'io'",
  "Scherm-in-scherm",
  "Skeudenn-ouzh-skeudenn",
  "Slika u slici",
  "Slika v sliki",
  "Slika-u-slici",
  "Tasvir ustida tasvir",
  "Vaizdas vaizde",
  "Vaizdas-vaizde",
  "Vatzib'al",
  "Vidèo incrustada",
  "Vídeo em janela flutuante",
  "Wobraz-we-wobrazu",
  "Ôbroz w ôbrazie",
  "Şəkil içində şəkil",
  "Şəkildə-Şəkil",
  "Εικόνα εντός εικόνας",
  "Выява ў выяве",
  "Відарыс у відарысе",
  "Дэлгэцэн доторх дэлгэц",
  "Зображення в зображенні",
  "Картина в картината",
  "Картинка в картинке",
  "Картинка в картинці",
  "Расм-дар-расм",
  "Слика во слика",
  "Слика у слици",
  "Суреттегі сурет",
  "Сүрөт ичиндеги сүрөт",
  "Նկար նկարի մեջ",
  "Նկարը նկարում",
  "Նկար֊նկարում",
  "תמונה בתוך תמונה",
  "تصویر در تصویر",
  "تصویر میں تصویر",
  "تصویر وِچ تصویر",
  "تصویردرتصویر",
  "شؽوات من شؽوات",
  "فديو معترِض",
  "نافذة ضمن النافذة",
  "وێنە-لەناو-وێنە",
  "चित्रात-चित्र",
  "पिक्चर में पिक्चर",
  "पिक्चर-इन-पिक्चर",
  "सावगारि-गेजेरौ-सावगारि",
  "চিত্ৰৰ ভিতৰত চিত্ৰ",
  "ছবির মধ্যে ছবি",
  "ছবির-মধ্যে-ছবি",
  "ছবিৰ-ওপৰত-ছবি",
  "ਤਸਵੀਰ-ਚ-ਤਸਵੀਰ",
  "ਤਸਵੀਰ-ਵਿੱਚ-ਤਸਵੀਰ",
  "ચિત્રમાં ચિત્ર",
  "ଛବି ମଧ୍ୟରେ ଛବି",
  "பிக்ச்சர்-இன்-பிக்ச்சர்",
  "చిత్రంలో చిత్రం",
  "ಚಿತ್ರದಲ್ಲಿ ಚಿತ್ರ",
  "ചിത്രത്തിനുള്ളിലെ ചിത്രം",
  "ചിത്രത്തിൽ ചിത്രം",
  "පින්තූරය-තුළ-පින්තූරය",
  "රූපයෙන් රූපයට",
  "การแสดงภาพซ้อนภาพ",
  "ภาพซ้อนภาพ",
  "ສະແດງຜົນຊ້ອນກັນ",
  "နှစ်ခုထပ်၍ကြည့်ခြင်း",
  "ရုပ်ပုံ -ထဲမှ- ရုပ်ပုံ",
  "გამოსახულება გამოსახულებაში",
  "ეკრანი-ეკრანში",
  "በሥዕል ውስጥ ሥዕል",
  "រូបក្នុងរូប\u{200B}",
  "ᱪᱤᱛᱟᱹᱨᱼᱵᱷᱤᱛᱨᱤᱼᱪᱤᱛᱟᱹᱨ",
  "ピクチャー イン ピクチャー",
  "ピクチャーインピクチャー",
  "子母畫面",
  "画中画",
  "畫中畫",
  "화면 속 화면",
}

hl.window_rule({
  name = "pip",
  match = {
    initial_class = "negative:^chrome-.*",
    title = "^(" .. table.concat(pip_titles, "|") .. ")$",
  },
  float = true,
  pin = true,
  keep_aspect_ratio = true,
  border_size = 0,
  size = "36% 34%",
  move = "monitor_w-window_w-24 monitor_h*0.06",
  opacity = "1.0 1.0",
})

-- Google Meet PiP uses the meeting title instead of "Picture-in-Picture".
-- Require float = true so regular tiled Meet browser tabs are never shrunk/pinned.
hl.window_rule({
  name = "google-meet-pip",
  match = {
    tag = "chromium-based-browser",
    title = "^Meet - .+",
    float = true,
  },
  float = true,
  pin = true,
  keep_aspect_ratio = true,
  border_size = 0,
  size = "36% 34%",
  move = "monitor_w-window_w-40 monitor_h-window_h-40",
  opacity = "1.0 1.0",
})

hl.window_rule({
  name = "webcam-overlay",
  match = { title = "^WebcamOverlay$" },
  float = true,
  pin = true,
  keep_aspect_ratio = true,
  border_size = 0,
  rounding = 16,
  move = "monitor_w-window_w-24 monitor_h-window_h-24",
  opacity = "1.0 1.0",
})

hl.window_rule({
  name = "localsend",
  match = { class = "^((org\\.localsend\\.)?localsend(_app)?)$" },
  float = true,
  center = true,
  size = "65% 70%",
})

hl.window_rule({
  name = "localsend-share",
  match = { class = "^Share$" },
  float = true,
  center = true,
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
  size = "55% 60%",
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
  size = "70% 70%",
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
  match = { class = "^(steam_app_\\d+|gamescope)$" },
  fullscreen = true,
  no_blur = true,
  idle_inhibit = "fullscreen",
  tag = "+game",
})

hl.window_rule({
  name = "games-tag",
  match = { tag = "game" },
  idle_inhibit = "fullscreen",
  no_blur = true,
})

-- Native Linux Steam games keep their own window class rather than
-- steam_app_<appid>, so detect them via SteamGameId in /proc/<pid>/environ
-- (ignoring browsers and terminals that inherit SteamGameId).
local function has_tag(window, name)
  for _, tag in ipairs(window.tags or {}) do
    if tag == name or tag == name .. "*" then
      return true
    end
  end
  return false
end

local function steam_game_id(pid)
  local file = pid and pid > 0 and io.open("/proc/" .. tostring(pid) .. "/environ", "rb")
  if not file then
    return nil
  end
  local env = "\0" .. (file:read("*a") or "")
  file:close()
  local id = env:match("%zSteamGameId=(%d+)%z")
  return id ~= "0" and id or nil
end

if hl and hl.on and not _G.NIXOS_HYPR_RELOADING then
  hl.on("window.open", function(window)
    if not window then
      return
    end
    local class = window.class or ""
    if class:match("^[Ss]team$") or class:match("^steam_app_") then
      return
    end
    if has_tag(window, "chromium-based-browser")
      or has_tag(window, "firefox-based-browser")
      or has_tag(window, "terminal")
    then
      return
    end
    if window.floating then
      return
    end
    if not steam_game_id(window.pid) then
      return
    end
    hl.dispatch(hl.dsp.window.tag({ tag = "+steam-game", window = window }))
    hl.dispatch(hl.dsp.window.tag({ tag = "+game", window = window }))
    if (window.fullscreen or 0) == 0 then
      hl.dispatch(hl.dsp.window.fullscreen({ mode = "fullscreen", action = "set", window = window }))
    end
  end)
end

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
  size = "60% 72%",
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
  "nixos-hotspot",
  "nixos-updates",
  "nixos-reload-popup",
  "nixos-tooltip",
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
