# Graph Report - nixos  (2026-12-23)

## Corpus Check
- 3 files · ~19,347 words
- Verdict: corpus is large enough that graph structure adds value.

## Summary
- 283 nodes · 401 edges · 29 communities (19 shown, 10 thin omitted)
- Extraction: 86% EXTRACTED · 14% INFERRED · 0% AMBIGUOUS · INFERRED: 58 edges (avg confidence: 0.87)
- Token cost: 0 input · 0 output

## Community Hubs (Navigation)
- Theme Templates and Material Tokens
- Runtime Boundary and Lucid ADRs
- Flake Layout and Agent Docs
- NixOS Installer Script
- Network Diagnostics Helpers
- nixos-theme Shell Script
- Quickshell Desktop Shell ADRs
- Cyan Landscape Wallpaper
- App Launcher Fuzzy Search
- Shell Settings Schema
- Granite Waves Wallpaper
- Tree Default Wallpaper
- Zen Browser Theme Tokens
- Fuji Wallpaper
- Firefly User Profile Avatar
- Hyprland Lua Settings
- Keybinds Parser Helper
- Skyscraper Wallpaper
- Smoky Forest Wallpaper
- Hyprland Lua Startup
- Hyprland Override Writer
- Theme Palette Helper
- nixos Glossary Index

## God Nodes (most connected - your core abstractions)
1. `install-nixos.sh script` - 12 edges
2. `alacritty.toml.tpl Template` - 12 edges
3. `colors.json.tpl Template` - 12 edges
4. `nixos-theme (matugen)` - 12 edges
5. `Token: colors.primary` - 11 edges
6. `main()` - 10 edges
7. `zen-colors.css.tpl Template` - 9 edges
8. `granite_waves.png (desktop wallpaper)` - 9 edges
9. `gtk-colors.css.tpl Template` - 8 edges
10. `nixvim-colors.lua.tpl Template` - 8 edges

## Surprising Connections (you probably didn't know these)
- `install-nixos.sh script` --calls--> `detect_gpu_profile()`  [EXTRACTED]
  install-nixos.sh → scripts/lib/host-tools.sh
- `Runtime State Directory ($XDG_STATE_HOME/nixos/)` --implements--> `Runtime Layer`  [EXTRACTED]
  docs/adr/0003-declarative-runtime-boundary-and-theme-engine.md → GLOSSARY.md
- `Domain Documentation Workflow` --references--> `Host`  [INFERRED]
  docs/agents/domain.md → GLOSSARY.md
- `Quickshell Desktop Shell (pkgs/nixos-shell)` --implements--> `Desktop Shell`  [EXTRACTED]
  docs/adr/0001-custom-quickshell-desktop-shell.md → GLOSSARY.md
- `Settings Window (settings.qml / settings.json)` --shares_data_with--> `Runtime Layer`  [EXTRACTED]
  docs/adr/0001-custom-quickshell-desktop-shell.md → GLOSSARY.md

## Import Cycles
- None detected.

## Hyperedges (group relationships)
- **Desktop Shell UI & Iconography Evolution** — docs_adr_0001_custom_quickshell_desktop_shell_quickshell, docs_adr_0008_modular_flyout_menus_and_minimal_bar_dual_access_menus, docs_adr_0009_declarative_topbar_and_filled_icons_topbar_nix, docs_adr_0014_material_symbols_desktop_shell_icons_material_symbols [EXTRACTED 1.00]
- **nixos-theme (matugen) Template Suite** — pkgs_nixos_theme_templates_alacritty_toml_template, pkgs_nixos_theme_templates_colors_json_template, pkgs_nixos_theme_templates_ghostty_template, pkgs_nixos_theme_templates_gtk_colors_css_template, pkgs_nixos_theme_templates_hyprland_colors_lua_template, pkgs_nixos_theme_templates_kitty_conf_template, pkgs_nixos_theme_templates_nixvim_colors_lua_template, pkgs_nixos_theme_templates_osc_colors_sh_template, pkgs_nixos_theme_templates_qt6ct_colors_conf_template, pkgs_nixos_theme_templates_tmux_colors_conf_template, pkgs_nixos_theme_templates_vtrgb_template, pkgs_nixos_theme_templates_zen_colors_css_template [EXTRACTED 1.00]
- **Live Material You Runtime Theme Pipeline** — glossary_theme_engine, docs_adr_0003_declarative_runtime_boundary_and_theme_engine_nixos_theme_matugen, docs_adr_0003_declarative_runtime_boundary_and_theme_engine_wallpaper_dir, docs_adr_0012_runtime_synced_boot_console_theme_vtrgb_sync, docs_adr_0006_hyprland_lua_ux_and_host_overrides_hyprland_lua [EXTRACTED 1.00]
- **Login, Lockscreen, and Sleep-Inhibitor Auth Stack** — docs_adr_0004_idle_lock_sleep_architecture_split_pam, docs_adr_0004_idle_lock_sleep_architecture_hypridle, docs_adr_0004_idle_lock_sleep_architecture_lock_before_sleep, docs_adr_0011_qylock_login_and_lockscreen_qylock [EXTRACTED 1.00]
- **Fuji Twilight Landscape Composition** — wallpaper_fuji_mount_fuji, wallpaper_fuji_lake_shoreline, wallpaper_fuji_analog_moody_style, wallpaper_fuji_color_palette [EXTRACTED 1.00]
- **Desktop UI & Browser Theme Templates** — pkgs_nixos_theme_templates_gtk_colors_css_template, pkgs_nixos_theme_templates_qt6ct_colors_conf_template, pkgs_nixos_theme_templates_hyprland_colors_lua_template, pkgs_nixos_theme_templates_zen_colors_css_template [INFERRED 0.85]
- **16-Color ANSI Terminal Palette Templates** — pkgs_nixos_theme_templates_alacritty_toml_template, pkgs_nixos_theme_templates_ghostty_template, pkgs_nixos_theme_templates_kitty_conf_template, pkgs_nixos_theme_templates_osc_colors_sh_template, pkgs_nixos_theme_templates_vtrgb_template [INFERRED 0.95]
- **Boot and Session Display Surfaces** — glossary_boot_console, glossary_login_screen, glossary_lockscreen [EXTRACTED 1.00]
- **Declarative Lucid Style Layer Components** — docs_adr_0015_declarative_lucid_style_layer_dual_style_layer, docs_adr_0015_declarative_lucid_style_layer_lucid_bar_split, docs_adr_0015_declarative_lucid_style_layer_look_and_motion, docs_adr_0015_declarative_lucid_style_layer_nixos_theme, docs_adr_0015_declarative_lucid_style_layer_lucid_overlays, docs_adr_0015_declarative_lucid_style_layer_desktop_widgets [EXTRACTED 1.00]

## Communities (29 total, 10 thin omitted)

### Community 0 - "Theme Templates and Material Tokens"
Cohesion: 0.08
Nodes (45): Alacritty Terminal, alacritty.toml.tpl Template, nixos-theme (matugen), colors.json.tpl Template, Token: colors.error, Token: mode, Token: colors.on_primary_container, Token: colors.on_secondary_container (+37 more)

### Community 1 - "Runtime Boundary and Lucid ADRs"
Cohesion: 0.08
Nodes (39): ADR-0003: Declarative vs Runtime Layer Boundary and Theme Engine, nixos-theme Wrapper (matugen), Single wallpaper/ Directory, Runtime State Directory ($XDG_STATE_HOME/nixos/), ADR-0004: Split Lockscreen PAM, hypridle, and Lock-Before-Sleep, hypridle Idle Timeouts, lock-before-sleep Delay Inhibitor, Split Lockscreen PAM Services (+31 more)

### Community 2 - "Flake Layout and Agent Docs"
Cohesion: 0.12
Nodes (18): AGENTS.md Agent Skills Configuration, rezwanahmedratul/nixos-rice GitHub Repository, ADR-0002: Host-Keyed Flake Layout and Baseline Stack, Host-Keyed Flake Configuration, Podman & sops-nix Baseline Services, Selectable Power Backend (nixos.power.backend), ADR-0005: Per-Profile GPU, PRIME Bus ID, NVIDIA, and VM Hardware, NVIDIA Open Kernel Modules & Hybrid iGPU-First (+10 more)

### Community 3 - "NixOS Installer Script"
Cohesion: 0.20
Nodes (14): detect_pci_bus_id(), ensure_build_memory(), get_build_flags(), has_battery(), nix_opt_quote(), nix_quote(), print_error(), print_header() (+6 more)

### Community 4 - "Network Diagnostics Helpers"
Cohesion: 0.14
Nodes (6): appendPingSample(), bandLabel(), bandSectionTitle(), formatBytes(), formatRate(), pingSampleValue()

### Community 5 - "nixos-theme Shell Script"
Cohesion: 0.26
Nodes (13): commit_outputs(), main(), notify_gtk(), notify_hyprland(), notify_terminals(), parse_args(), replay_osc(), resolve_inputs() (+5 more)

### Community 6 - "Quickshell Desktop Shell ADRs"
Cohesion: 0.16
Nodes (14): ADR-0001: Custom Quickshell Desktop Shell, Quickshell Desktop Shell (pkgs/nixos-shell), Settings Window (settings.qml / settings.json), wttr.in Weather Integration, On-Screen Keyboard (ydotool), ADR-0008: Modular Flyout Menus, Minimal Top Bar, and BlueZ, BlueZ Declarative Enablement, Dual-Access Flyout Menus & Control Center (+6 more)

### Community 7 - "Cyan Landscape Wallpaper"
Cohesion: 0.25
Nodes (9): Calm Alpine Lake, Cyan / Teal Monochromatic Palette with Warm Sun Accent, Hexagonal Lens Flare Bokeh, Serene & Contemplative Mood, Layered Mountain Ranges, Framing Conifer / Pine Trees, Silhouetted Stag (Deer), Rising Sun with Concentric Halo (+1 more)

### Community 8 - "App Launcher Fuzzy Search"
Cohesion: 0.49
Nodes (9): entryAcronym(), entryName(), entrySearchText(), entrySubtext(), fuzzyScore(), keywordText(), sortedEntries(), termMatches() (+1 more)

### Community 9 - "Shell Settings Schema"
Cohesion: 0.36
Nodes (7): applyJson(), clampInt(), coerceValue(), defaultFor(), envBool(), envWorkspaceStyle(), resetAll()

### Community 10 - "Granite Waves Wallpaper"
Cohesion: 0.33
Nodes (8): Cluttered decaying apartment interior, Overcast backlit window and misty cityscape, Low-key charcoal/slate palette with magenta-crimson accent, granite_waves.png (desktop wallpaper), Oppressive melancholic psychological horror mood, Seated figure in office chair, Shadow creature with dripping crimson-magenta face, Dark atmospheric anime digital illustration style

### Community 11 - "Tree Default Wallpaper"
Cohesion: 0.31
Nodes (7): Autumn Deciduous Foliage, Evergreen Conifer Silhouettes, Diagonal Sunlight & Valley Mist, Misty Autumn Forest Landscape, Atmospheric Mood: Serene, Moody & Low-Glare, Accent Palette: Crimson, Burnt Orange & Amber, Dominant Palette: Deep Forest Green & Misty Teal

### Community 12 - "Zen Browser Theme Tokens"
Cohesion: 0.29
Nodes (7): Token: colors.on_error, Token: colors.on_primary, Token: colors.on_secondary, Token: colors.on_tertiary, Token: colors.surface_dim, zen-colors.css.tpl Template, Zen Browser

### Community 13 - "Fuji Wallpaper"
Cohesion: 0.48
Nodes (6): Analog Film Moody Minimalism, Desaturated Slate & Charcoal Palette, Fuji Wallpaper (fuji.jpg), Lakeside Town & Calm Lake, Mount Fuji, Serene Twilight Atmosphere

### Community 14 - "Firefly User Profile Avatar"
Cohesion: 0.47
Nodes (6): User Avatar for Firefly Host Display Manager, Lock Screen, or Desktop Shell, Warm Olive-Yellow Highlights on Deep Charcoal-Black Background, Firefly Host User Profile Portrait (profile.jpg), Casual, Relaxed, Warm Evening Mood, Portrait of Young South Asian Man with Glasses and Patterned Shirt, Low-Key Candid Selfie Portrait with Blurred Sidebars

### Community 16 - "Keybinds Parser Helper"
Cohesion: 0.53
Nodes (4): categorizeBind(), formatModmask(), normalizeFallback(), parseLiveBinds()

### Community 17 - "Skyscraper Wallpaper"
Cohesion: 0.40
Nodes (5): Emerald Green and Deep Dark Teal Palette, Dark-Mode Desktop Wallpaper Asset, Futuristic Cyberpunk Data-Tunnel Mood, Abstract 3D Radial Block Extrusion, Generative 3D Digital Voxel Art

### Community 18 - "Smoky Forest Wallpaper"
Cohesion: 0.60
Nodes (5): Muted Warm-Neutral Smoky Palette, Minimal Moody Desktop Backdrop, Secluded Wooden Cabin in Mist, smoky.jpg (Misty Forest Desktop Wallpaper), Fog-Shrouded Coniferous Forest

### Community 19 - "Hyprland Lua Startup"
Cohesion: 1.00
Nodes (3): build_shell_env_exports(), on_hyprland_start(), shell_quote()

## Knowledge Gaps
- **60 isolated node(s):** `Alacritty Terminal`, `Token: colors.on_primary_container`, `Token: colors.on_secondary_container`, `Token: colors.on_surface_variant`, `Token: colors.on_tertiary_container` (+55 more)
  These have ≤1 connection - possible missing edges or undocumented components. (Counts symbols only; 92 node(s) total have ≤1 connection when file, concept and rationale nodes are included.)
- **10 thin communities (<3 nodes) omitted from report** — run `graphify query` to explore isolated nodes.

## Suggested Questions
_Questions this graph is uniquely positioned to answer:_

- **Why does `Desktop Shell` connect `Runtime Boundary and Lucid ADRs` to `Quickshell Desktop Shell ADRs`?**
  _High betweenness centrality (0.029) - this node is a cross-community bridge._
- **Are the 5 inferred relationships involving `alacritty.toml.tpl Template` (e.g. with `Alacritty Terminal` and `ghostty.tpl Template`) actually correct?**
  _`alacritty.toml.tpl Template` has 5 INFERRED edges - model-reasoned connections that need verification._
- **What connects `Alacritty Terminal`, `Token: colors.on_primary_container`, `Token: colors.on_secondary_container` to the rest of the system?**
  _60 weakly-connected nodes found - possible documentation gaps or missing edges._
- **Should `Theme Templates and Material Tokens` be split into smaller, more focused modules?**
  _Cohesion score 0.08080808080808081 - nodes in this community are weakly interconnected._
- **Why does `Host` connect `Flake Layout and Agent Docs` to `Runtime Boundary and Lucid ADRs`?**
  _High betweenness centrality (0.025) - this node is a cross-community bridge._
- **Are the 3 inferred relationships involving `nixos-theme (matugen)` (e.g. with `colors.json.tpl Template` and `qt6ct-colors.conf.tpl Template`) actually correct?**
  _`nixos-theme (matugen)` has 3 INFERRED edges - model-reasoned connections that need verification._
- **Should `Runtime Boundary and Lucid ADRs` be split into smaller, more focused modules?**
  _Cohesion score 0.07692307692307693 - nodes in this community are weakly interconnected._