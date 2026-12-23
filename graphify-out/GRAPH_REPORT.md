# Graph Report - nixos  (2026-12-23)

## Corpus Check
- 7 files · ~23,074 words
- Verdict: corpus is large enough that graph structure adds value.

## Summary
- 301 nodes · 413 edges · 30 communities (19 shown, 11 thin omitted)
- Extraction: 86% EXTRACTED · 14% INFERRED · 0% AMBIGUOUS · INFERRED: 58 edges (avg confidence: 0.87)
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
- Bar Group Helper
- Google Sans Flex Font License

## God Nodes (most connected - your core abstractions)
1. `install-nixos.sh script` - 12 edges
2. `alacritty.toml.tpl Template` - 12 edges
3. `colors.json.tpl Template` - 12 edges
4. `nixos-theme (matugen)` - 12 edges
5. `Token: colors.primary` - 11 edges
6. `main()` - 10 edges
7. `zen-colors.css.tpl Template` - 9 edges
8. `granite_waves.png (desktop wallpaper)` - 9 edges
9. `FlyoutHeader.qml` - 9 edges
10. `gtk-colors.css.tpl Template` - 8 edges

## Surprising Connections (you probably didn't know these)
- `install-nixos.sh script` --calls--> `detect_gpu_profile()`  [EXTRACTED]
  install-nixos.sh → scripts/lib/host-tools.sh
- `nixos-theme Wrapper (matugen)` --implements--> `Theme Engine`  [EXTRACTED]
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
- **Single-Shell Transparent Bar Architecture & Plan Docs** — docs_adr_0016_single_shell_transparent_bar_and_flyouts_adr_0016, docs_desktop_shell_doc, docs_plans_single_shell_transparent_bar_plan [EXTRACTED 1.00]
- **Status Group Flyout Menus** — glossary_status_group, docs_desktop_shell_wifimenu, docs_desktop_shell_bluetoothmenu, docs_desktop_shell_audiomenu, docs_desktop_shell_powermenu [EXTRACTED 1.00]
- **Unified FlyoutHeader Menu Suite** — docs_desktop_shell_flyoutheader, docs_desktop_shell_wifimenu, docs_desktop_shell_bluetoothmenu, docs_desktop_shell_audiomenu, docs_desktop_shell_powermenu, docs_desktop_shell_weatherpopup, docs_desktop_shell_notificationsmenu, docs_desktop_shell_clockmenu, docs_desktop_shell_todomenu [EXTRACTED 1.00]

## Communities (30 total, 11 thin omitted)

### Community 0 - "Matugen Theme Templates & Color Tokens"
Cohesion: 0.07
Nodes (52): Alacritty Terminal, alacritty.toml.tpl Template, nixos-theme (matugen), colors.json.tpl Template, Token: colors.error, Token: mode, Token: colors.on_error, Token: colors.on_primary (+44 more)

### Community 1 - "Hyprland UX, Launcher & Transparent Shell Bar"
Cohesion: 0.07
Nodes (29): ADR-0006: Hyprland Lua UX, Keybinding Reconciliation, and Host Overrides, Borderless Material 3 Window Geometry, Hyprland Native Lua Config (configType = lua), Reconciled Hyprland Keybindings & Gestures, ADR-0013: Minimal Unified Launcher and Editable Clipboard, Unified LauncherModal (apps, power, clipboard, emoji), ADR-0016: Single-Style Transparent Top Bar, Status Group Trigger, and Redesigned Flyout Menus, Center Weather Readout (+21 more)

### Community 2 - "Flake Architecture, Hosts & Hardware Profiles"
Cohesion: 0.12
Nodes (19): AGENTS.md Agent Skills Configuration, rezwanahmedratul/nixos-rice GitHub Repository, ADR-0002: Host-Keyed Flake Layout and Baseline Stack, Host-Keyed Flake Configuration, Podman & sops-nix Baseline Services, Selectable Power Backend (nixos.power.backend), ADR-0005: Per-Profile GPU, PRIME Bus ID, NVIDIA, and VM Hardware, NVIDIA Open Kernel Modules & Hybrid iGPU-First (+11 more)

### Community 3 - "Theme Engine, Lockscreen & Auth Boundary"
Cohesion: 0.16
Nodes (19): ADR-0003: Declarative vs Runtime Layer Boundary and Theme Engine, nixos-theme Wrapper (matugen), Single wallpaper/ Directory, Runtime State Directory ($XDG_STATE_HOME/nixos/), ADR-0004: Split Lockscreen PAM, hypridle, and Lock-Before-Sleep, hypridle Idle Timeouts, lock-before-sleep Delay Inhibitor, Split Lockscreen PAM Services (+11 more)

### Community 4 - "NixOS Installer Script"
Cohesion: 0.20
Nodes (14): detect_pci_bus_id(), ensure_build_memory(), get_build_flags(), has_battery(), nix_opt_quote(), nix_quote(), print_error(), print_header() (+6 more)

### Community 5 - "Network & Ping Helpers"
Cohesion: 0.14
Nodes (6): appendPingSample(), bandLabel(), bandSectionTitle(), formatBytes(), formatRate(), pingSampleValue()

### Community 6 - "nixos-theme Script Pipeline"
Cohesion: 0.24
Nodes (14): commit_outputs(), enrich_colors_and_state(), main(), notify_gtk(), notify_hyprland(), notify_terminals(), parse_args(), replay_osc() (+6 more)

### Community 7 - "Quickshell Desktop Shell & Flyout Menus"
Cohesion: 0.16
Nodes (14): ADR-0001: Custom Quickshell Desktop Shell, Quickshell Desktop Shell (pkgs/nixos-shell), Settings Window (settings.qml / settings.json), wttr.in Weather Integration, On-Screen Keyboard (ydotool), ADR-0008: Modular Flyout Menus, Minimal Top Bar, and BlueZ, BlueZ Declarative Enablement, Dual-Access Flyout Menus & Control Center (+6 more)

### Community 8 - "Cyan Landscape Wallpaper Analysis"
Cohesion: 0.25
Nodes (9): Calm Alpine Lake, Cyan / Teal Monochromatic Palette with Warm Sun Accent, Hexagonal Lens Flare Bokeh, Serene & Contemplative Mood, Layered Mountain Ranges, Framing Conifer / Pine Trees, Silhouetted Stag (Deer), Rising Sun with Concentric Halo (+1 more)

### Community 9 - "App Search & Fuzzy Matching"
Cohesion: 0.49
Nodes (9): entryAcronym(), entryName(), entrySearchText(), entrySubtext(), fuzzyScore(), keywordText(), sortedEntries(), termMatches() (+1 more)

### Community 10 - "Granite Waves Wallpaper Analysis"
Cohesion: 0.33
Nodes (8): Cluttered decaying apartment interior, Overcast backlit window and misty cityscape, Low-key charcoal/slate palette with magenta-crimson accent, granite_waves.png (desktop wallpaper), Oppressive melancholic psychological horror mood, Seated figure in office chair, Shadow creature with dripping crimson-magenta face, Dark atmospheric anime digital illustration style

### Community 11 - "Settings Schema & Coercion"
Cohesion: 0.39
Nodes (6): applyJson(), clampInt(), coerceValue(), defaultFor(), envBool(), resetAll()

### Community 12 - "Tree Autumn Forest Wallpaper Analysis"
Cohesion: 0.31
Nodes (7): Autumn Deciduous Foliage, Evergreen Conifer Silhouettes, Diagonal Sunlight & Valley Mist, Misty Autumn Forest Landscape, Atmospheric Mood: Serene, Moody & Low-Glare, Accent Palette: Crimson, Burnt Orange & Amber, Dominant Palette: Deep Forest Green & Misty Teal

### Community 13 - "Fuji Twilight Wallpaper Analysis"
Cohesion: 0.48
Nodes (6): Analog Film Moody Minimalism, Desaturated Slate & Charcoal Palette, Fuji Wallpaper (fuji.jpg), Lakeside Town & Calm Lake, Mount Fuji, Serene Twilight Atmosphere

### Community 14 - "User Profile Portrait Analysis"
Cohesion: 0.47
Nodes (6): User Avatar for Firefly Host Display Manager, Lock Screen, or Desktop Shell, Warm Olive-Yellow Highlights on Deep Charcoal-Black Background, Firefly Host User Profile Portrait (profile.jpg), Casual, Relaxed, Warm Evening Mood, Portrait of Young South Asian Man with Glasses and Patterned Shirt, Low-Key Candid Selfie Portrait with Blurred Sidebars

### Community 16 - "Keybinds Parser & Categorization"
Cohesion: 0.53
Nodes (4): categorizeBind(), formatModmask(), normalizeFallback(), parseLiveBinds()

### Community 17 - "Skyscraper Wallpaper Analysis"
Cohesion: 0.40
Nodes (5): Emerald Green and Deep Dark Teal Palette, Dark-Mode Desktop Wallpaper Asset, Futuristic Cyberpunk Data-Tunnel Mood, Abstract 3D Radial Block Extrusion, Generative 3D Digital Voxel Art

### Community 18 - "Smoky Forest Wallpaper Analysis"
Cohesion: 0.60
Nodes (5): Muted Warm-Neutral Smoky Palette, Minimal Moody Desktop Backdrop, Secluded Wooden Cabin in Mist, smoky.jpg (Misty Forest Desktop Wallpaper), Fog-Shrouded Coniferous Forest

### Community 19 - "Hyprland Lua Startup Script"
Cohesion: 1.00
Nodes (3): build_shell_env_exports(), on_hyprland_start(), shell_quote()

## Knowledge Gaps
- **68 isolated node(s):** `Alacritty Terminal`, `Token: colors.on_error`, `Token: colors.on_primary`, `Token: colors.on_primary_container`, `Token: colors.on_secondary` (+63 more)
  These have ≤1 connection - possible missing edges or undocumented components. (Counts symbols only; 102 node(s) total have ≤1 connection when file, concept and rationale nodes are included.)
- **11 thin communities (<3 nodes) omitted from report** — run `graphify query` to explore isolated nodes.

## Suggested Questions
_Questions this graph is uniquely positioned to answer:_

- **Why does `Desktop Shell Reference (docs/desktop-shell.md)` connect `Hyprland UX, Launcher & Transparent Shell Bar` to `Flake Architecture, Hosts & Hardware Profiles`?**
  _High betweenness centrality (0.032) - this node is a cross-community bridge._
- **Are the 5 inferred relationships involving `alacritty.toml.tpl Template` (e.g. with `Alacritty Terminal` and `ghostty.tpl Template`) actually correct?**
  _`alacritty.toml.tpl Template` has 5 INFERRED edges - model-reasoned connections that need verification._
- **What connects `Alacritty Terminal`, `Token: colors.on_error`, `Token: colors.on_primary` to the rest of the system?**
  _68 weakly-connected nodes found - possible documentation gaps or missing edges._
- **Should `Matugen Theme Templates & Color Tokens` be split into smaller, more focused modules?**
  _Cohesion score 0.06711915535444947 - nodes in this community are weakly interconnected._
- **Why does `Runtime Layer` connect `Theme Engine, Lockscreen & Auth Boundary` to `Hyprland UX, Launcher & Transparent Shell Bar`, `Quickshell Desktop Shell & Flyout Menus`?**
  _High betweenness centrality (0.032) - this node is a cross-community bridge._
- **Are the 3 inferred relationships involving `nixos-theme (matugen)` (e.g. with `colors.json.tpl Template` and `qt6ct-colors.conf.tpl Template`) actually correct?**
  _`nixos-theme (matugen)` has 3 INFERRED edges - model-reasoned connections that need verification._
- **Should `Hyprland UX, Launcher & Transparent Shell Bar` be split into smaller, more focused modules?**
  _Cohesion score 0.0659536541889483 - nodes in this community are weakly interconnected._