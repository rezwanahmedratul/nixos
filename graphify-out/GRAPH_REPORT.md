# Graph Report - nixos  (2026-12-25)

## Corpus Check
- 13 files · ~26,439 words
- Verdict: corpus is large enough that graph structure adds value.

## Summary
- 361 nodes · 475 edges · 40 communities (23 shown, 17 thin omitted)
- Extraction: 88% EXTRACTED · 12% INFERRED · 0% AMBIGUOUS · INFERRED: 57 edges (avg confidence: 0.86)
- Token cost: 0 input · 0 output

## Community Hubs (Navigation)
- Community 0
- Community 1
- Community 2
- Community 3
- Community 4
- Community 5
- Community 6
- Community 7
- Community 8
- Community 9
- Community 10
- Community 11
- Community 12
- Community 13
- Community 14
- Community 15
- Community 16
- Community 17
- Community 18
- Community 19
- Community 20
- Community 21
- Community 22
- Community 23
- Community 24
- Community 25
- Community 26
- Community 28
- Community 31
- Community 32
- Community 33
- Community 34
- Community 35
- Community 36

## God Nodes (most connected - your core abstractions)
1. `install-nixos.sh script` - 12 edges
2. `alacritty.toml.tpl Template` - 12 edges
3. `colors.json.tpl Template` - 12 edges
4. `nixos-theme (matugen)` - 12 edges
5. `Token: colors.primary` - 11 edges
6. `main()` - 11 edges
7. `daemon` - 11 edges
8. `zen-colors.css.tpl Template` - 9 edges
9. `gtk-colors.css.tpl Template` - 8 edges
10. `nixvim-colors.lua.tpl Template` - 8 edges

## Surprising Connections (you probably didn't know these)
- `install-nixos.sh script` --calls--> `detect_gpu_profile()`  [EXTRACTED]
  install-nixos.sh → scripts/lib/host-tools.sh
- `ADR-0017: Declarative-only Shell & No Settings Window` --configures--> `Desktop Shell`  [EXTRACTED]
  docs/adr/0017-declarative-only-shell-no-settings-window.md → GLOSSARY.md
- `ADR-0017: Declarative-only Shell & No Settings Window` --enforces--> `Declarative Layer`  [EXTRACTED]
  docs/adr/0017-declarative-only-shell-no-settings-window.md → GLOSSARY.md
- `ADR-0018: Howdy Face Auth & PAM Split` --excludes--> `Login Screen`  [EXTRACTED]
  docs/adr/0018-howdy-face-auth-and-pam-split.md → GLOSSARY.md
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

## Communities (40 total, 17 thin omitted)

### Community 0 - "Community 0"
Cohesion: 0.07
Nodes (52): Alacritty Terminal, alacritty.toml.tpl Template, nixos-theme (matugen), colors.json.tpl Template, Token: colors.error, Token: mode, Token: colors.on_error, Token: colors.on_primary (+44 more)

### Community 1 - "Community 1"
Cohesion: 0.09
Nodes (8): decodeANC(), emit(), emitErr(), emitStatus(), main(), newDaemon(), daemon, inMsg

### Community 2 - "Community 2"
Cohesion: 0.09
Nodes (24): ADR-0003: Declarative vs Runtime Layer Boundary and Theme Engine, nixos-theme Wrapper (matugen), Single wallpaper/ Directory, Runtime State Directory ($XDG_STATE_HOME/nixos/), ADR-0004: Split Lockscreen PAM, hypridle, and Lock-Before-Sleep, hypridle Idle Timeouts, lock-before-sleep Delay Inhibitor, Split Lockscreen PAM Services (+16 more)

### Community 3 - "Community 3"
Cohesion: 0.10
Nodes (15): assert, cm, color, fs, path, vm, wins, assert (+7 more)

### Community 4 - "Community 4"
Cohesion: 0.14
Nodes (21): Boot Console, Declarative Layer, Desktop Shell, Flyout Menu, Host, services.howdy (nixos-lock-face), Lid Guard, Lockscreen (+13 more)

### Community 5 - "Community 5"
Cohesion: 0.20
Nodes (14): detect_pci_bus_id(), ensure_build_memory(), get_build_flags(), has_battery(), nix_opt_quote(), nix_quote(), print_error(), print_header() (+6 more)

### Community 6 - "Community 6"
Cohesion: 0.14
Nodes (6): appendPingSample(), bandLabel(), bandSectionTitle(), formatBytes(), formatRate(), pingSampleValue()

### Community 7 - "Community 7"
Cohesion: 0.23
Nodes (15): commit_outputs(), enrich_colors_and_state(), main(), notify_gtk(), notify_hyprland(), notify_terminals(), notify_vicinae(), parse_args() (+7 more)

### Community 8 - "Community 8"
Cohesion: 0.18
Nodes (12): ADR-0001: Custom Quickshell Desktop Shell, Quickshell Desktop Shell (pkgs/nixos-shell), Settings Window (settings.qml / settings.json), wttr.in Weather Integration, On-Screen Keyboard (ydotool), ADR-0008: Modular Flyout Menus, Minimal Top Bar, and BlueZ, BlueZ Declarative Enablement, Dual-Access Flyout Menus & Control Center (+4 more)

### Community 9 - "Community 9"
Cohesion: 0.18
Nodes (11): ADR-0002: Host-Keyed Flake Layout and Baseline Stack, Host-Keyed Flake Configuration, Podman & sops-nix Baseline Services, Selectable Power Backend (nixos.power.backend), ADR-0005: Per-Profile GPU, PRIME Bus ID, NVIDIA, and VM Hardware, NVIDIA Open Kernel Modules & Hybrid iGPU-First, Null-Checked PRIME Bus IDs, VM VirtIO-GPU Hyprland Quirks (+3 more)

### Community 10 - "Community 10"
Cohesion: 0.25
Nodes (9): Calm Alpine Lake, Cyan / Teal Monochromatic Palette with Warm Sun Accent, Hexagonal Lens Flare Bokeh, Serene & Contemplative Mood, Layered Mountain Ranges, Framing Conifer / Pine Trees, Silhouetted Stag (Deer), Rising Sun with Concentric Halo (+1 more)

### Community 11 - "Community 11"
Cohesion: 0.49
Nodes (9): entryAcronym(), entryName(), entrySearchText(), entrySubtext(), fuzzyScore(), keywordText(), sortedEntries(), termMatches() (+1 more)

### Community 12 - "Community 12"
Cohesion: 0.33
Nodes (8): Cluttered decaying apartment interior, Overcast backlit window and misty cityscape, Low-key charcoal/slate palette with magenta-crimson accent, granite_waves.png (desktop wallpaper), Oppressive melancholic psychological horror mood, Seated figure in office chair, Shadow creature with dripping crimson-magenta face, Dark atmospheric anime digital illustration style

### Community 13 - "Community 13"
Cohesion: 0.36
Nodes (7): colorLuminance(), contrastRatio(), pickReadableAccent(), preferDarkInk(), relativeLuminance(), sampleZoneLuminance(), srgbToLinear()

### Community 14 - "Community 14"
Cohesion: 0.31
Nodes (7): Autumn Deciduous Foliage, Evergreen Conifer Silhouettes, Diagonal Sunlight & Valley Mist, Misty Autumn Forest Landscape, Atmospheric Mood: Serene, Moody & Low-Glare, Accent Palette: Crimson, Burnt Orange & Amber, Dominant Palette: Deep Forest Green & Misty Teal

### Community 15 - "Community 15"
Cohesion: 0.29
Nodes (8): ADR-0014 Material Symbols Rounded, ADR-0016 Single-Style Transparent Bar, Desktop Shell Documentation, Phase 5: Settings Window, Checks & Docs Cleanup, Implementation Plan: Single-Style Transparent Top Bar, Status Group & Flyout Redesign, Declarative-to-Runtime JSON Payloads, Architecture Deepening Plan, Status Group Trigger

### Community 17 - "Community 17"
Cohesion: 0.48
Nodes (6): Analog Film Moody Minimalism, Desaturated Slate & Charcoal Palette, Fuji Wallpaper (fuji.jpg), Lakeside Town & Calm Lake, Mount Fuji, Serene Twilight Atmosphere

### Community 18 - "Community 18"
Cohesion: 0.47
Nodes (6): User Avatar for Firefly Host Display Manager, Lock Screen, or Desktop Shell, Warm Olive-Yellow Highlights on Deep Charcoal-Black Background, Firefly Host User Profile Portrait (profile.jpg), Casual, Relaxed, Warm Evening Mood, Portrait of Young South Asian Man with Glasses and Patterned Shirt, Low-Key Candid Selfie Portrait with Blurred Sidebars

### Community 19 - "Community 19"
Cohesion: 0.53
Nodes (4): categorizeBind(), formatModmask(), normalizeFallback(), parseLiveBinds()

### Community 20 - "Community 20"
Cohesion: 0.40
Nodes (5): Emerald Green and Deep Dark Teal Palette, Dark-Mode Desktop Wallpaper Asset, Futuristic Cyberpunk Data-Tunnel Mood, Abstract 3D Radial Block Extrusion, Generative 3D Digital Voxel Art

### Community 21 - "Community 21"
Cohesion: 0.60
Nodes (3): clampInt(), coerceValue(), defaultFor()

### Community 22 - "Community 22"
Cohesion: 0.60
Nodes (5): Muted Warm-Neutral Smoky Palette, Minimal Moody Desktop Backdrop, Secluded Wooden Cabin in Mist, smoky.jpg (Misty Forest Desktop Wallpaper), Fog-Shrouded Coniferous Forest

### Community 24 - "Community 24"
Cohesion: 1.00
Nodes (3): build_shell_env_exports(), on_hyprland_start(), shell_quote()

## Knowledge Gaps
- **73 isolated node(s):** `Alacritty Terminal`, `Token: colors.on_error`, `Token: colors.on_primary`, `Token: colors.on_primary_container`, `Token: colors.on_secondary` (+68 more)
  These have ≤1 connection - possible missing edges or undocumented components. (Counts symbols only; 144 node(s) total have ≤1 connection when file, concept and rationale nodes are included.)
- **17 thin communities (<3 nodes) omitted from report** — run `graphify query` to explore isolated nodes.

## Suggested Questions
_Questions this graph is uniquely positioned to answer:_

- **Are the 5 inferred relationships involving `alacritty.toml.tpl Template` (e.g. with `Alacritty Terminal` and `ghostty.tpl Template`) actually correct?**
  _`alacritty.toml.tpl Template` has 5 INFERRED edges - model-reasoned connections that need verification._
- **What connects `Alacritty Terminal`, `Token: colors.on_error`, `Token: colors.on_primary` to the rest of the system?**
  _73 weakly-connected nodes found - possible documentation gaps or missing edges._
- **Should `Community 0` be split into smaller, more focused modules?**
  _Cohesion score 0.06711915535444947 - nodes in this community are weakly interconnected._
- **Are the 3 inferred relationships involving `nixos-theme (matugen)` (e.g. with `colors.json.tpl Template` and `qt6ct-colors.conf.tpl Template`) actually correct?**
  _`nixos-theme (matugen)` has 3 INFERRED edges - model-reasoned connections that need verification._
- **Should `Community 1` be split into smaller, more focused modules?**
  _Cohesion score 0.09274193548387097 - nodes in this community are weakly interconnected._
- **Should `Community 2` be split into smaller, more focused modules?**
  _Cohesion score 0.09230769230769231 - nodes in this community are weakly interconnected._
- **Should `Community 3` be split into smaller, more focused modules?**
  _Cohesion score 0.09881422924901186 - nodes in this community are weakly interconnected._