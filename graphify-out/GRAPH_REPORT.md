# Graph Report - nixos  (2026-12-25)

## Corpus Check
- 2 files · ~26,498 words
- Verdict: corpus is large enough that graph structure adds value.

## Summary
- 370 nodes · 482 edges · 42 communities (24 shown, 18 thin omitted)
- Extraction: 88% EXTRACTED · 12% INFERRED · 0% AMBIGUOUS · INFERRED: 57 edges (avg confidence: 0.86)
- Token cost: 0 input · 0 output

## Community Hubs (Navigation)
- Matugen Theme Templates & Color Tokens
- Hyprland UX, Launcher & Transparent Shell Bar
- Flake Architecture, Hosts & Hardware Profiles
- Theme Engine, Lockscreen & Auth Boundary
- NixOS Installer Script
- Network & Ping Helpers
- nixos-theme Script Pipeline
- Quickshell Desktop Shell & Flyout Menus
- Cyan Landscape Wallpaper Analysis
- App Search & Fuzzy Matching
- Granite Waves Wallpaper Analysis
- Settings Schema & Coercion
- Tree Autumn Forest Wallpaper Analysis
- Fuji Twilight Wallpaper Analysis
- User Profile Portrait Analysis
- Hyprland Lua Settings Helpers
- Keybinds Parser & Categorization
- Skyscraper Wallpaper Analysis
- Smoky Forest Wallpaper Analysis
- Hyprland Lua Startup Script
- Hyprland Override Writer
- Theme Palette Builder
- Hyprland Lua Keybind Helpers
- Bar Group Helper
- Google Sans Flex Font License
- Emoji Data Filter
- Path URL Helper
- Hyprland Lua Animations
- Hyprland Lua Window Rules
- Community 30
- Community 33
- Community 34
- Community 35
- Community 36
- Community 37
- Community 38

## God Nodes (most connected - your core abstractions)
1. `install-nixos.sh script` - 12 edges
2. `alacritty.toml.tpl Template` - 12 edges
3. `colors.json.tpl Template` - 12 edges
4. `nixos-theme (matugen)` - 12 edges
5. `daemon` - 11 edges
6. `main()` - 11 edges
7. `Token: colors.primary` - 11 edges
8. `zen-colors.css.tpl Template` - 9 edges
9. `gtk-colors.css.tpl Template` - 8 edges
10. `nixvim-colors.lua.tpl Template` - 8 edges

## Surprising Connections (you probably didn't know these)
- `install-nixos.sh script` --calls--> `detect_gpu_profile()`  [EXTRACTED]
  install-nixos.sh → scripts/lib/host-tools.sh
- `ADR-0018: Howdy Face Auth & PAM Split` --excludes--> `Boot Console`  [EXTRACTED]
  docs/adr/0018-howdy-face-auth-and-pam-split.md → GLOSSARY.md
- `ADR-0017: Declarative-only Shell & No Settings Window` --enforces--> `Declarative Layer`  [EXTRACTED]
  docs/adr/0017-declarative-only-shell-no-settings-window.md → GLOSSARY.md
- `ADR-0017: Declarative-only Shell & No Settings Window` --configures--> `Desktop Shell`  [EXTRACTED]
  docs/adr/0017-declarative-only-shell-no-settings-window.md → GLOSSARY.md
- `ADR-0018: Howdy Face Auth & PAM Split` --configures--> `Lockscreen`  [EXTRACTED]
  docs/adr/0018-howdy-face-auth-and-pam-split.md → GLOSSARY.md

## Import Cycles
- None detected.

## Hyperedges (group relationships)
- **nixos-theme (matugen) Template Suite** — pkgs_nixos_theme_templates_alacritty_toml_template, pkgs_nixos_theme_templates_colors_json_template, pkgs_nixos_theme_templates_ghostty_template, pkgs_nixos_theme_templates_gtk_colors_css_template, pkgs_nixos_theme_templates_hyprland_colors_lua_template, pkgs_nixos_theme_templates_kitty_conf_template, pkgs_nixos_theme_templates_nixvim_colors_lua_template, pkgs_nixos_theme_templates_osc_colors_sh_template, pkgs_nixos_theme_templates_qt6ct_colors_conf_template, pkgs_nixos_theme_templates_tmux_colors_conf_template, pkgs_nixos_theme_templates_vtrgb_template, pkgs_nixos_theme_templates_zen_colors_css_template [EXTRACTED 1.00]
- **Live Material You Runtime Theme Pipeline** — docs_adr_0003_declarative_runtime_boundary_and_theme_engine_nixos_theme_matugen, docs_adr_0003_declarative_runtime_boundary_and_theme_engine_wallpaper_dir, docs_adr_0012_runtime_synced_boot_console_theme_vtrgb_sync, docs_adr_0006_hyprland_lua_ux_and_host_overrides_hyprland_lua [EXTRACTED 1.00]
- **Login, Lockscreen, and Sleep-Inhibitor Auth Stack** — docs_adr_0004_idle_lock_sleep_architecture_split_pam, docs_adr_0004_idle_lock_sleep_architecture_hypridle, docs_adr_0004_idle_lock_sleep_architecture_lock_before_sleep, docs_adr_0011_qylock_login_and_lockscreen_qylock [EXTRACTED 1.00]
- **Single-Shell Transparent Bar Architecture & Plan Docs** — docs_desktop_shell_doc, docs_plans_single_shell_transparent_bar_plan [EXTRACTED 1.00]
- **Fuji Twilight Landscape Composition** — wallpaper_fuji_mount_fuji, wallpaper_fuji_lake_shoreline, wallpaper_fuji_analog_moody_style, wallpaper_fuji_color_palette [EXTRACTED 1.00]
- **Desktop UI & Browser Theme Templates** — pkgs_nixos_theme_templates_gtk_colors_css_template, pkgs_nixos_theme_templates_qt6ct_colors_conf_template, pkgs_nixos_theme_templates_hyprland_colors_lua_template, pkgs_nixos_theme_templates_zen_colors_css_template [INFERRED 0.85]
- **16-Color ANSI Terminal Palette Templates** — pkgs_nixos_theme_templates_alacritty_toml_template, pkgs_nixos_theme_templates_ghostty_template, pkgs_nixos_theme_templates_kitty_conf_template, pkgs_nixos_theme_templates_osc_colors_sh_template, pkgs_nixos_theme_templates_vtrgb_template [INFERRED 0.95]

## Communities (42 total, 18 thin omitted)

### Community 0 - "Matugen Theme Templates & Color Tokens"
Cohesion: 0.07
Nodes (52): Alacritty Terminal, alacritty.toml.tpl Template, nixos-theme (matugen), colors.json.tpl Template, Token: colors.error, Token: mode, Token: colors.on_error, Token: colors.on_primary (+44 more)

### Community 1 - "Hyprland UX, Launcher & Transparent Shell Bar"
Cohesion: 0.09
Nodes (8): decodeANC(), emit(), emitErr(), emitStatus(), main(), newDaemon(), daemon, inMsg

### Community 2 - "Flake Architecture, Hosts & Hardware Profiles"
Cohesion: 0.09
Nodes (24): ADR-0003: Declarative vs Runtime Layer Boundary and Theme Engine, nixos-theme Wrapper (matugen), Single wallpaper/ Directory, Runtime State Directory ($XDG_STATE_HOME/nixos/), ADR-0004: Split Lockscreen PAM, hypridle, and Lock-Before-Sleep, hypridle Idle Timeouts, lock-before-sleep Delay Inhibitor, Split Lockscreen PAM Services (+16 more)

### Community 3 - "Theme Engine, Lockscreen & Auth Boundary"
Cohesion: 0.10
Nodes (15): assert, cm, color, fs, path, vm, wins, assert (+7 more)

### Community 4 - "NixOS Installer Script"
Cohesion: 0.14
Nodes (21): Boot Console, Declarative Layer, Desktop Shell, Flyout Menu, Host, services.howdy (nixos-lock-face), Lid Guard, Lockscreen (+13 more)

### Community 5 - "Network & Ping Helpers"
Cohesion: 0.20
Nodes (14): detect_pci_bus_id(), ensure_build_memory(), get_build_flags(), has_battery(), nix_opt_quote(), nix_quote(), print_error(), print_header() (+6 more)

### Community 6 - "nixos-theme Script Pipeline"
Cohesion: 0.14
Nodes (6): appendPingSample(), bandLabel(), bandSectionTitle(), formatBytes(), formatRate(), pingSampleValue()

### Community 7 - "Quickshell Desktop Shell & Flyout Menus"
Cohesion: 0.23
Nodes (15): commit_outputs(), enrich_colors_and_state(), main(), notify_gtk(), notify_hyprland(), notify_terminals(), notify_vicinae(), parse_args() (+7 more)

### Community 8 - "Cyan Landscape Wallpaper Analysis"
Cohesion: 0.18
Nodes (12): ADR-0001: Custom Quickshell Desktop Shell, Quickshell Desktop Shell (pkgs/nixos-shell), Settings Window (settings.qml / settings.json), wttr.in Weather Integration, On-Screen Keyboard (ydotool), ADR-0008: Modular Flyout Menus, Minimal Top Bar, and BlueZ, BlueZ Declarative Enablement, Dual-Access Flyout Menus & Control Center (+4 more)

### Community 9 - "App Search & Fuzzy Matching"
Cohesion: 0.18
Nodes (11): ADR-0002: Host-Keyed Flake Layout and Baseline Stack, Host-Keyed Flake Configuration, Podman & sops-nix Baseline Services, Selectable Power Backend (nixos.power.backend), ADR-0005: Per-Profile GPU, PRIME Bus ID, NVIDIA, and VM Hardware, NVIDIA Open Kernel Modules & Hybrid iGPU-First, Null-Checked PRIME Bus IDs, VM VirtIO-GPU Hyprland Quirks (+3 more)

### Community 10 - "Granite Waves Wallpaper Analysis"
Cohesion: 0.25
Nodes (9): Calm Alpine Lake, Cyan / Teal Monochromatic Palette with Warm Sun Accent, Hexagonal Lens Flare Bokeh, Serene & Contemplative Mood, Layered Mountain Ranges, Framing Conifer / Pine Trees, Silhouetted Stag (Deer), Rising Sun with Concentric Halo (+1 more)

### Community 11 - "Settings Schema & Coercion"
Cohesion: 0.49
Nodes (9): entryAcronym(), entryName(), entrySearchText(), entrySubtext(), fuzzyScore(), keywordText(), sortedEntries(), termMatches() (+1 more)

### Community 12 - "Tree Autumn Forest Wallpaper Analysis"
Cohesion: 0.33
Nodes (8): Cluttered decaying apartment interior, Overcast backlit window and misty cityscape, Low-key charcoal/slate palette with magenta-crimson accent, granite_waves.png (desktop wallpaper), Oppressive melancholic psychological horror mood, Seated figure in office chair, Shadow creature with dripping crimson-magenta face, Dark atmospheric anime digital illustration style

### Community 13 - "Fuji Twilight Wallpaper Analysis"
Cohesion: 0.25
Nodes (9): ADR-0014 Material Symbols Rounded, ADR-0016 Single-style transparent bar and flyouts, desktopShell namespace, Desktop Shell Documentation, Phase 5: Settings Window, Checks & Docs Cleanup, Implementation Plan: Single-Style Transparent Top Bar, Status Group & Flyout Redesign, Status Group trigger, Unified icon-anchored Flyout Menus (+1 more)

### Community 14 - "User Profile Portrait Analysis"
Cohesion: 0.36
Nodes (7): colorLuminance(), contrastRatio(), pickReadableAccent(), preferDarkInk(), relativeLuminance(), sampleZoneLuminance(), srgbToLinear()

### Community 15 - "Hyprland Lua Settings Helpers"
Cohesion: 0.31
Nodes (7): Autumn Deciduous Foliage, Evergreen Conifer Silhouettes, Diagonal Sunlight & Valley Mist, Misty Autumn Forest Landscape, Atmospheric Mood: Serene, Moody & Low-Glare, Accent Palette: Crimson, Burnt Orange & Amber, Dominant Palette: Deep Forest Green & Misty Teal

### Community 17 - "Skyscraper Wallpaper Analysis"
Cohesion: 0.48
Nodes (6): Analog Film Moody Minimalism, Desaturated Slate & Charcoal Palette, Fuji Wallpaper (fuji.jpg), Lakeside Town & Calm Lake, Mount Fuji, Serene Twilight Atmosphere

### Community 18 - "Smoky Forest Wallpaper Analysis"
Cohesion: 0.47
Nodes (6): User Avatar for Firefly Host Display Manager, Lock Screen, or Desktop Shell, Warm Olive-Yellow Highlights on Deep Charcoal-Black Background, Firefly Host User Profile Portrait (profile.jpg), Casual, Relaxed, Warm Evening Mood, Portrait of Young South Asian Man with Glasses and Patterned Shirt, Low-Key Candid Selfie Portrait with Blurred Sidebars

### Community 19 - "Hyprland Lua Startup Script"
Cohesion: 0.53
Nodes (4): categorizeBind(), formatModmask(), normalizeFallback(), parseLiveBinds()

### Community 20 - "Hyprland Override Writer"
Cohesion: 0.33
Nodes (5): creation_rules, key_groups, path_regex, age, keys

### Community 21 - "Theme Palette Builder"
Cohesion: 0.40
Nodes (5): Emerald Green and Deep Dark Teal Palette, Dark-Mode Desktop Wallpaper Asset, Futuristic Cyberpunk Data-Tunnel Mood, Abstract 3D Radial Block Extrusion, Generative 3D Digital Voxel Art

### Community 22 - "Hyprland Lua Keybind Helpers"
Cohesion: 0.60
Nodes (3): clampInt(), coerceValue(), defaultFor()

### Community 23 - "Bar Group Helper"
Cohesion: 0.60
Nodes (5): Muted Warm-Neutral Smoky Palette, Minimal Moody Desktop Backdrop, Secluded Wooden Cabin in Mist, smoky.jpg (Misty Forest Desktop Wallpaper), Fog-Shrouded Coniferous Forest

### Community 25 - "Emoji Data Filter"
Cohesion: 1.00
Nodes (3): build_shell_env_exports(), on_hyprland_start(), shell_quote()

## Knowledge Gaps
- **77 isolated node(s):** `Alacritty Terminal`, `Token: colors.on_error`, `Token: colors.on_primary`, `Token: colors.on_primary_container`, `Token: colors.on_secondary` (+72 more)
  These have ≤1 connection - possible missing edges or undocumented components. (Counts symbols only; 151 node(s) total have ≤1 connection when file, concept and rationale nodes are included.)
- **18 thin communities (<3 nodes) omitted from report** — run `graphify query` to explore isolated nodes.

## Suggested Questions
_Questions this graph is uniquely positioned to answer:_

- **Are the 5 inferred relationships involving `alacritty.toml.tpl Template` (e.g. with `Alacritty Terminal` and `ghostty.tpl Template`) actually correct?**
  _`alacritty.toml.tpl Template` has 5 INFERRED edges - model-reasoned connections that need verification._
- **What connects `Alacritty Terminal`, `Token: colors.on_error`, `Token: colors.on_primary` to the rest of the system?**
  _77 weakly-connected nodes found - possible documentation gaps or missing edges._
- **Should `Matugen Theme Templates & Color Tokens` be split into smaller, more focused modules?**
  _Cohesion score 0.06711915535444947 - nodes in this community are weakly interconnected._
- **Are the 3 inferred relationships involving `nixos-theme (matugen)` (e.g. with `colors.json.tpl Template` and `qt6ct-colors.conf.tpl Template`) actually correct?**
  _`nixos-theme (matugen)` has 3 INFERRED edges - model-reasoned connections that need verification._
- **Should `Hyprland UX, Launcher & Transparent Shell Bar` be split into smaller, more focused modules?**
  _Cohesion score 0.09274193548387097 - nodes in this community are weakly interconnected._
- **Should `Flake Architecture, Hosts & Hardware Profiles` be split into smaller, more focused modules?**
  _Cohesion score 0.09230769230769231 - nodes in this community are weakly interconnected._
- **Should `Theme Engine, Lockscreen & Auth Boundary` be split into smaller, more focused modules?**
  _Cohesion score 0.09881422924901186 - nodes in this community are weakly interconnected._