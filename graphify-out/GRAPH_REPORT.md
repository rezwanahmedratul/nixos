# Graph Report - nixos  (2026-12-25)

## Corpus Check
- 46 files · ~26,346 words
- Verdict: corpus is large enough that graph structure adds value.
- Unclassified: 219 file(s) not represented in the graph (top: .nix 112, .qml 92, (none) 12)
- WARNING: 219 of 286 files seen (77%) have no supported extractor and are missing from this graph entirely. It may look complete while representing only part of the codebase.

## Summary
- 349 nodes · 465 edges · 37 communities (22 shown, 15 thin omitted)
- Extraction: 87% EXTRACTED · 13% INFERRED · 0% AMBIGUOUS · INFERRED: 62 edges (avg confidence: 0.86)
- Token cost: 0 input · 0 output

## Graph Freshness
- Built from commit: `6906dc82`
- Run `git rev-parse HEAD` and compare to check if the graph is stale.
- Run `graphify update .` after code changes (no API cost).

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
- Path URL Helper
- Hyprland Lua Window Rules
- GitHub Issue Tracker & Wayfinding Conventions
- Canonical Triage Labels
- Phase 3: Transparent Top Bar, Weather Readout & Status Group
- Phase 4: Icon-Anchored FlyoutMenu & Redesigned Individual Menus

## God Nodes (most connected - your core abstractions)
1. `install-nixos.sh script` - 12 edges
2. `alacritty.toml.tpl Template` - 12 edges
3. `colors.json.tpl Template` - 12 edges
4. `nixos-theme (matugen)` - 12 edges
5. `main()` - 11 edges
6. `daemon` - 11 edges
7. `Token: colors.primary` - 11 edges
8. `zen-colors.css.tpl Template` - 9 edges
9. `granite_waves.png (desktop wallpaper)` - 9 edges
10. `gtk-colors.css.tpl Template` - 8 edges

## Surprising Connections (you probably didn't know these)
- `install-nixos.sh script` --calls--> `detect_gpu_profile()`  [EXTRACTED]
  install-nixos.sh → scripts/lib/host-tools.sh
- `nixos-theme Wrapper (matugen)` --implements--> `Theme Engine`  [EXTRACTED]
  docs/adr/0003-declarative-runtime-boundary-and-theme-engine.md → GLOSSARY.md
- `Runtime State Directory ($XDG_STATE_HOME/nixos/)` --implements--> `Runtime Layer`  [EXTRACTED]
  docs/adr/0003-declarative-runtime-boundary-and-theme-engine.md → GLOSSARY.md
- `Declarative Hard-Gate Pipeline` --implements--> `Declarative Layer`  [INFERRED]
  docs/plans/single-shell-transparent-bar.md → GLOSSARY.md
- `Settings Window (settings.qml / settings.json)` --shares_data_with--> `Runtime Layer`  [EXTRACTED]
  docs/adr/0001-custom-quickshell-desktop-shell.md → GLOSSARY.md

## Import Cycles
- None detected.

## Hyperedges (group relationships)
- **nixos-theme (matugen) Template Suite** — pkgs_nixos_theme_templates_alacritty_toml_template, pkgs_nixos_theme_templates_colors_json_template, pkgs_nixos_theme_templates_ghostty_template, pkgs_nixos_theme_templates_gtk_colors_css_template, pkgs_nixos_theme_templates_hyprland_colors_lua_template, pkgs_nixos_theme_templates_kitty_conf_template, pkgs_nixos_theme_templates_nixvim_colors_lua_template, pkgs_nixos_theme_templates_osc_colors_sh_template, pkgs_nixos_theme_templates_qt6ct_colors_conf_template, pkgs_nixos_theme_templates_tmux_colors_conf_template, pkgs_nixos_theme_templates_vtrgb_template, pkgs_nixos_theme_templates_zen_colors_css_template [EXTRACTED 1.00]
- **Live Material You Runtime Theme Pipeline** — glossary_theme_engine, docs_adr_0003_declarative_runtime_boundary_and_theme_engine_nixos_theme_matugen, docs_adr_0003_declarative_runtime_boundary_and_theme_engine_wallpaper_dir, docs_adr_0012_runtime_synced_boot_console_theme_vtrgb_sync, docs_adr_0006_hyprland_lua_ux_and_host_overrides_hyprland_lua [EXTRACTED 1.00]
- **Login, Lockscreen, and Sleep-Inhibitor Auth Stack** — docs_adr_0004_idle_lock_sleep_architecture_split_pam, docs_adr_0004_idle_lock_sleep_architecture_hypridle, docs_adr_0004_idle_lock_sleep_architecture_lock_before_sleep, docs_adr_0011_qylock_login_and_lockscreen_qylock [EXTRACTED 1.00]
- **Single-Shell Transparent Bar Architecture & Plan Docs** — docs_desktop_shell_doc, docs_plans_single_shell_transparent_bar_plan [EXTRACTED 1.00]
- **Fuji Twilight Landscape Composition** — wallpaper_fuji_mount_fuji, wallpaper_fuji_lake_shoreline, wallpaper_fuji_analog_moody_style, wallpaper_fuji_color_palette [EXTRACTED 1.00]
- **Desktop UI & Browser Theme Templates** — pkgs_nixos_theme_templates_gtk_colors_css_template, pkgs_nixos_theme_templates_qt6ct_colors_conf_template, pkgs_nixos_theme_templates_hyprland_colors_lua_template, pkgs_nixos_theme_templates_zen_colors_css_template [INFERRED 0.85]
- **16-Color ANSI Terminal Palette Templates** — pkgs_nixos_theme_templates_alacritty_toml_template, pkgs_nixos_theme_templates_ghostty_template, pkgs_nixos_theme_templates_kitty_conf_template, pkgs_nixos_theme_templates_osc_colors_sh_template, pkgs_nixos_theme_templates_vtrgb_template [INFERRED 0.95]

## Communities (37 total, 15 thin omitted)

### Community 0 - "Matugen Theme Templates & Color Tokens"
Cohesion: 0.07
Nodes (52): Alacritty Terminal, alacritty.toml.tpl Template, nixos-theme (matugen), colors.json.tpl Template, Token: colors.error, Token: mode, Token: colors.on_error, Token: colors.on_primary (+44 more)

### Community 1 - "Hyprland UX, Launcher & Transparent Shell Bar"
Cohesion: 0.09
Nodes (26): ADR-0003: Declarative vs Runtime Layer Boundary and Theme Engine, nixos-theme Wrapper (matugen), Single wallpaper/ Directory, Runtime State Directory ($XDG_STATE_HOME/nixos/), ADR-0004: Split Lockscreen PAM, hypridle, and Lock-Before-Sleep, hypridle Idle Timeouts, lock-before-sleep Delay Inhibitor, Split Lockscreen PAM Services (+18 more)

### Community 2 - "Flake Architecture, Hosts & Hardware Profiles"
Cohesion: 0.10
Nodes (15): assert, cm, color, fs, path, vm, wins, assert (+7 more)

### Community 3 - "Theme Engine, Lockscreen & Auth Boundary"
Cohesion: 0.20
Nodes (14): detect_pci_bus_id(), ensure_build_memory(), get_build_flags(), has_battery(), nix_opt_quote(), nix_quote(), print_error(), print_header() (+6 more)

### Community 4 - "NixOS Installer Script"
Cohesion: 0.14
Nodes (6): appendPingSample(), bandLabel(), bandSectionTitle(), formatBytes(), formatRate(), pingSampleValue()

### Community 5 - "Network & Ping Helpers"
Cohesion: 0.23
Nodes (15): commit_outputs(), enrich_colors_and_state(), main(), notify_gtk(), notify_hyprland(), notify_terminals(), notify_vicinae(), parse_args() (+7 more)

### Community 6 - "nixos-theme Script Pipeline"
Cohesion: 0.16
Nodes (14): ADR-0002: Host-Keyed Flake Layout and Baseline Stack, Host-Keyed Flake Configuration, Podman & sops-nix Baseline Services, Selectable Power Backend (nixos.power.backend), ADR-0005: Per-Profile GPU, PRIME Bus ID, NVIDIA, and VM Hardware, NVIDIA Open Kernel Modules & Hybrid iGPU-First, Null-Checked PRIME Bus IDs, VM VirtIO-GPU Hyprland Quirks (+6 more)

### Community 7 - "Quickshell Desktop Shell & Flyout Menus"
Cohesion: 0.10
Nodes (21): ADR-0001: Custom Quickshell Desktop Shell, Quickshell Desktop Shell (pkgs/nixos-shell), Settings Window (settings.qml / settings.json), wttr.in Weather Integration, On-Screen Keyboard (ydotool), ADR-0006: Hyprland Lua UX, Keybinding Reconciliation, and Host Overrides, Borderless Material 3 Window Geometry, Hyprland Native Lua Config (configType = lua) (+13 more)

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
Cohesion: 0.31
Nodes (7): Autumn Deciduous Foliage, Evergreen Conifer Silhouettes, Diagonal Sunlight & Valley Mist, Misty Autumn Forest Landscape, Atmospheric Mood: Serene, Moody & Low-Glare, Accent Palette: Crimson, Burnt Orange & Amber, Dominant Palette: Deep Forest Green & Misty Teal

### Community 12 - "Tree Autumn Forest Wallpaper Analysis"
Cohesion: 0.29
Nodes (8): ADR-0014 Material Symbols Rounded, ADR-0016 Single-Style Transparent Bar, Desktop Shell Documentation, Phase 5: Settings Window, Checks & Docs Cleanup, Implementation Plan: Single-Style Transparent Top Bar, Status Group & Flyout Redesign, Declarative-to-Runtime JSON Payloads, Architecture Deepening Plan, Status Group Trigger

### Community 13 - "Fuji Twilight Wallpaper Analysis"
Cohesion: 0.60
Nodes (3): clampInt(), coerceValue(), defaultFor()

### Community 15 - "Hyprland Lua Settings Helpers"
Cohesion: 0.43
Nodes (5): contrastRatio(), preferDarkInk(), relativeLuminance(), sampleZoneLuminance(), srgbToLinear()

### Community 16 - "Keybinds Parser & Categorization"
Cohesion: 0.48
Nodes (6): Analog Film Moody Minimalism, Desaturated Slate & Charcoal Palette, Fuji Wallpaper (fuji.jpg), Lakeside Town & Calm Lake, Mount Fuji, Serene Twilight Atmosphere

### Community 17 - "Skyscraper Wallpaper Analysis"
Cohesion: 0.47
Nodes (6): User Avatar for Firefly Host Display Manager, Lock Screen, or Desktop Shell, Warm Olive-Yellow Highlights on Deep Charcoal-Black Background, Firefly Host User Profile Portrait (profile.jpg), Casual, Relaxed, Warm Evening Mood, Portrait of Young South Asian Man with Glasses and Patterned Shirt, Low-Key Candid Selfie Portrait with Blurred Sidebars

### Community 19 - "Hyprland Lua Startup Script"
Cohesion: 0.53
Nodes (4): categorizeBind(), formatModmask(), normalizeFallback(), parseLiveBinds()

### Community 20 - "Hyprland Override Writer"
Cohesion: 0.40
Nodes (5): Emerald Green and Deep Dark Teal Palette, Dark-Mode Desktop Wallpaper Asset, Futuristic Cyberpunk Data-Tunnel Mood, Abstract 3D Radial Block Extrusion, Generative 3D Digital Voxel Art

### Community 21 - "Theme Palette Builder"
Cohesion: 0.60
Nodes (5): Muted Warm-Neutral Smoky Palette, Minimal Moody Desktop Backdrop, Secluded Wooden Cabin in Mist, smoky.jpg (Misty Forest Desktop Wallpaper), Fog-Shrouded Coniferous Forest

### Community 22 - "Hyprland Lua Keybind Helpers"
Cohesion: 1.00
Nodes (3): build_shell_env_exports(), on_hyprland_start(), shell_quote()

### Community 23 - "Bar Group Helper"
Cohesion: 0.09
Nodes (8): decodeANC(), emit(), emitErr(), emitStatus(), main(), newDaemon(), daemon, inMsg

## Knowledge Gaps
- **65 isolated node(s):** `Alacritty Terminal`, `Token: colors.on_error`, `Token: colors.on_primary`, `Token: colors.on_primary_container`, `Token: colors.on_secondary` (+60 more)
  These have ≤1 connection - possible missing edges or undocumented components. (Counts symbols only; 135 node(s) total have ≤1 connection when file, concept and rationale nodes are included.)
- **15 thin communities (<3 nodes) omitted from report** — run `graphify query` to explore isolated nodes.

## Suggested Questions
_Questions this graph is uniquely positioned to answer:_

- **Why does `Runtime Layer` connect `Hyprland UX, Launcher & Transparent Shell Bar` to `Quickshell Desktop Shell & Flyout Menus`?**
  _High betweenness centrality (0.010) - this node is a cross-community bridge._
- **Are the 5 inferred relationships involving `alacritty.toml.tpl Template` (e.g. with `Alacritty Terminal` and `ghostty.tpl Template`) actually correct?**
  _`alacritty.toml.tpl Template` has 5 INFERRED edges - model-reasoned connections that need verification._
- **What connects `Alacritty Terminal`, `Token: colors.on_error`, `Token: colors.on_primary` to the rest of the system?**
  _65 weakly-connected nodes found - possible documentation gaps or missing edges._
- **Should `Matugen Theme Templates & Color Tokens` be split into smaller, more focused modules?**
  _Cohesion score 0.06711915535444947 - nodes in this community are weakly interconnected._
- **Are the 3 inferred relationships involving `nixos-theme (matugen)` (e.g. with `colors.json.tpl Template` and `qt6ct-colors.conf.tpl Template`) actually correct?**
  _`nixos-theme (matugen)` has 3 INFERRED edges - model-reasoned connections that need verification._
- **Should `Hyprland UX, Launcher & Transparent Shell Bar` be split into smaller, more focused modules?**
  _Cohesion score 0.09113300492610837 - nodes in this community are weakly interconnected._
- **Should `Flake Architecture, Hosts & Hardware Profiles` be split into smaller, more focused modules?**
  _Cohesion score 0.09881422924901186 - nodes in this community are weakly interconnected._