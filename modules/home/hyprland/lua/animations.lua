local cfg = NIXOS_HYPR or {}

hl.config({
  animations = {
    enabled = cfg.animationsEnable ~= false,
  },
})

-- Illogical Impulse (ii) springy spatial + Material 3 easing curves
hl.curve("expressiveFastSpatial",    { type = "bezier", points = { { 0.42, 1.67 }, { 0.21, 0.90 } } })
hl.curve("expressiveSlowSpatial",    { type = "bezier", points = { { 0.39, 1.29 }, { 0.35, 0.98 } } })
hl.curve("expressiveDefaultSpatial", { type = "bezier", points = { { 0.38, 1.21 }, { 0.22, 1.00 } } })
hl.curve("m3EmphasizedDecel",        { type = "bezier", points = { { 0.05, 0.7 },  { 0.1, 1.0 } } })
hl.curve("m3EmphasizedAccel",        { type = "bezier", points = { { 0.3, 0.0 },   { 0.8, 0.15 } } })
hl.curve("m3Standard",               { type = "bezier", points = { { 0.2, 0.0 },   { 0.0, 1.0 } } })
hl.curve("menu_decel",               { type = "bezier", points = { { 0.1, 1.0 },   { 0.0, 1.0 } } })
hl.curve("menu_accel",               { type = "bezier", points = { { 0.52, 0.03 }, { 0.72, 0.08 } } })
hl.curve("stall",                    { type = "bezier", points = { { 1.0, -0.1 },  { 0.7, 0.85 } } })

hl.animation({ leaf = "global",           enabled = true, speed = 4.0, bezier = "m3Standard" })
hl.animation({ leaf = "border",           enabled = true, speed = 4.5, bezier = "m3Standard" })
hl.animation({ leaf = "windows",          enabled = true, speed = 3.0, bezier = "m3EmphasizedDecel", style = "popin 80%" })
hl.animation({ leaf = "windowsIn",        enabled = true, speed = 3.0, bezier = "m3EmphasizedDecel", style = "popin 80%" })
hl.animation({ leaf = "windowsOut",       enabled = true, speed = 2.0, bezier = "m3EmphasizedDecel", style = "popin 90%" })
hl.animation({ leaf = "windowsMove",      enabled = true, speed = 3.0, bezier = "expressiveDefaultSpatial", style = "slide" })
hl.animation({ leaf = "fade",             enabled = true, speed = 3.0, bezier = "m3Standard" })
hl.animation({ leaf = "fadeIn",           enabled = true, speed = 3.0, bezier = "m3EmphasizedDecel" })
hl.animation({ leaf = "fadeOut",          enabled = true, speed = 2.0, bezier = "m3EmphasizedDecel" })
hl.animation({ leaf = "layers",           enabled = true, speed = 2.7, bezier = "m3EmphasizedDecel", style = "popin 93%" })
hl.animation({ leaf = "layersIn",         enabled = true, speed = 2.7, bezier = "m3EmphasizedDecel", style = "popin 93%" })
hl.animation({ leaf = "layersOut",        enabled = true, speed = 2.4, bezier = "menu_accel", style = "popin 94%" })
hl.animation({ leaf = "fadeLayersIn",     enabled = true, speed = 0.5, bezier = "menu_decel" })
hl.animation({ leaf = "fadeLayersOut",    enabled = true, speed = 2.7, bezier = "stall" })
hl.animation({ leaf = "workspaces",       enabled = true, speed = 7.0, bezier = "menu_decel", style = "slide" })
hl.animation({ leaf = "specialWorkspace", enabled = true, speed = 2.8, bezier = "m3EmphasizedDecel", style = "slidevert" })
