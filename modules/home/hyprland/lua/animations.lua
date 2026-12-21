local cfg = NIXOS_HYPR or {}

hl.config({
  animations = {
    enabled = cfg.animationsEnable ~= false,
  },
})

-- Material 3 non-looping easing curves
hl.curve("m3EmphasizedDecel", { type = "bezier", points = { { 0.05, 0.7 }, { 0.1, 1.0 } } })
hl.curve("m3EmphasizedAccel", { type = "bezier", points = { { 0.3, 0.0 }, { 0.8, 0.15 } } })
hl.curve("m3Standard",        { type = "bezier", points = { { 0.2, 0.0 }, { 0.0, 1.0 } } })

hl.animation({ leaf = "global",           enabled = true, speed = 4.0, bezier = "m3Standard" })
hl.animation({ leaf = "border",           enabled = true, speed = 4.5, bezier = "m3Standard" })
hl.animation({ leaf = "windows",          enabled = true, speed = 4.0, bezier = "m3EmphasizedDecel", style = "popin 85%" })
hl.animation({ leaf = "windowsIn",        enabled = true, speed = 4.0, bezier = "m3EmphasizedDecel", style = "popin 85%" })
hl.animation({ leaf = "windowsOut",       enabled = true, speed = 2.5, bezier = "m3EmphasizedAccel", style = "popin 85%" })
hl.animation({ leaf = "windowsMove",      enabled = true, speed = 3.5, bezier = "m3Standard" })
hl.animation({ leaf = "fade",             enabled = true, speed = 3.0, bezier = "m3Standard" })
hl.animation({ leaf = "fadeIn",           enabled = true, speed = 3.0, bezier = "m3EmphasizedDecel" })
hl.animation({ leaf = "fadeOut",          enabled = true, speed = 2.0, bezier = "m3EmphasizedAccel" })
hl.animation({ leaf = "layers",           enabled = true, speed = 3.5, bezier = "m3EmphasizedDecel", style = "fade" })
hl.animation({ leaf = "layersIn",         enabled = true, speed = 3.5, bezier = "m3EmphasizedDecel", style = "fade" })
hl.animation({ leaf = "layersOut",        enabled = true, speed = 2.0, bezier = "m3EmphasizedAccel", style = "fade" })
hl.animation({ leaf = "fadeLayersIn",     enabled = true, speed = 3.0, bezier = "m3EmphasizedDecel" })
hl.animation({ leaf = "fadeLayersOut",    enabled = true, speed = 2.0, bezier = "m3EmphasizedAccel" })
hl.animation({ leaf = "workspaces",       enabled = true, speed = 4.0, bezier = "m3EmphasizedDecel", style = "slide" })
hl.animation({ leaf = "specialWorkspace", enabled = true, speed = 4.0, bezier = "m3EmphasizedDecel", style = "slidevert" })
