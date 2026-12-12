# Graph Report - nixos-rice  (2026-12-12)

## Corpus Check
- 381 files · ~139,105 words
- Verdict: corpus is large enough that graph structure adds value.
- Unclassified: 420 file(s) not represented in the graph (top: .nix 270, .qml 116, (none) 18)
- WARNING: 420 of 801 files seen (52%) have no supported extractor and are missing from this graph entirely. It may look complete while representing only part of the codebase.

## Summary
- 1896 nodes · 2685 edges · 228 communities (122 shown, 106 thin omitted)
- Extraction: 88% EXTRACTED · 12% INFERRED · 0% AMBIGUOUS · INFERRED: 327 edges (avg confidence: 0.85)
- Token cost: 0 input · 0 output

## Community Hubs (Navigation)
- Community 0
- Community 1
- Community 3
- Community 4
- Community 5
- Community 6
- Community 7
- Community 8
- Community 9
- Community 10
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
- Community 27
- Community 28
- Community 29
- Community 30
- Community 31
- Community 32
- Community 33
- Community 34
- Community 35
- Community 36
- Community 37
- Community 38
- Community 39
- Community 40
- Community 41
- Community 42
- Community 43
- Community 45
- Community 46
- Community 47
- Community 48
- Community 49
- Community 50
- Community 51
- Community 52
- Community 53
- Community 54
- Community 55
- Community 56
- Community 57
- Community 58
- Community 59
- Community 60
- Community 61
- Community 62
- Community 63
- Community 64
- Community 65
- Community 66
- Community 67
- Community 68
- Community 69
- Community 70
- Community 71
- Community 72
- Community 73
- Community 74
- Community 75
- Community 76
- Community 77
- Community 78
- Community 79
- Community 80
- Community 81
- Community 82
- Community 83
- Community 84
- Community 85
- Community 86
- Community 87
- Community 88
- Community 89
- Community 90
- Community 91
- Community 92
- Community 93
- Community 94
- Community 96
- Community 97
- Community 98
- Community 99
- Community 100
- Community 101
- Community 102
- Community 104
- Community 105
- Community 106
- Community 107
- Community 108
- Community 109
- Community 110
- Community 111
- Community 112
- Community 113
- Community 114
- Community 115
- Community 117
- Community 118
- Community 119
- Community 120
- Community 121
- Community 122
- Community 123
- Community 124
- Community 125
- Community 126
- Community 127
- Community 128
- Community 129
- Community 131
- Community 132
- Community 133
- Community 134
- Community 135
- Community 136
- Community 137
- Community 138
- Community 139
- Community 140
- Community 141
- Community 142
- Community 143
- Community 144
- Community 145
- Community 146
- Community 147
- Community 148
- Community 149
- Community 150
- Community 151
- Community 152
- Community 153
- Community 154
- Community 155
- Community 156
- Community 157
- Community 158
- Community 159
- Community 160
- Community 161
- Community 162
- Community 164
- Community 165
- Community 167
- Community 169
- Community 170
- Community 171
- Community 172
- Community 173
- Community 174
- Community 175
- Community 176
- Community 177
- Community 178
- Community 179
- Community 180
- Community 181
- Community 182
- Community 183
- Community 184
- Community 185
- Community 186
- Community 187
- Community 188
- Community 189
- Community 190
- Community 191
- Community 192
- Community 193
- Community 194
- Community 195
- Community 196
- Community 197
- Community 198
- Community 199
- Community 200
- Community 201
- Community 202
- Community 203
- Community 204
- Community 205
- Community 206
- Community 207
- Community 208
- Community 209
- Community 210
- Community 211
- Community 212
- Community 213
- Community 214
- Community 215
- Community 216
- Community 217
- Community 218
- Community 219
- Community 220
- Community 221
- Community 222
- Community 223
- Community 224
- Community 225
- Community 226

## God Nodes (most connected - your core abstractions)
1. `upgrade-2.3-to-2.4.sh script` - 15 edges
2. `nixos-managing Skill` - 12 edges
3. `build_output()` - 11 edges
4. `main()` - 10 edges
5. `main()` - 10 edges
6. `install-nixos.sh script` - 9 edges
7. `install-nixos.sh script` - 9 edges
8. `omanix-audio-tuning.sh script` - 9 edges
9. `omanix-bar.sh script` - 9 edges
10. `ZaneyOS` - 9 edges

## Surprising Connections (you probably didn't know these)
- `ZaneyOS` --references--> `MIT License`  [INFERRED]
  example/nixos/README.md → example/nixos/LICENSE.md
- `Omanix (NixOS Port of Omarchy Quattro)` --conceptually_related_to--> `NixOS Flakes Architecture (flake.nix, flake.lock, specialArgs)`  [INFERRED]
  example/omanix/README.md → example/nixos/nixos-managing/configuration.md
- `Ephemeral Root Strategies (tmpfs root, btrfs rollback-to-blank, ZFS rollback-to-blank)` --conceptually_related_to--> `Systemd-in-Initrd Remote SSH Unlock (port 2222)`  [INFERRED]
  example/nixos/nixos-managing/impermanence.md → example/nixos/nixos-managing/luks.md
- `Declarative vs Runtime Ephemeral Overlay Rule` --semantically_similar_to--> `Omanix Declarative Theming Guide`  [INFERRED] [semantically similar]
  example/omanix/docs/state-layout.md → example/omanix/docs/style.md
- `Yazi Modular Configuration` --references--> `compress.yazi`  [EXTRACTED]
  example/nixos/WARP.md → example/nixos/modules/home/yazi/plugins/compress.yazi/README.md

## Import Cycles
- None detected.

## Hyperedges (group relationships)
- **nixos-managing Operational Skill and Reference Guides** — example_nixos_nixos_managing_skill_nixos_managing_skill, example_nixos_nixos_managing_anti_patterns_doc, example_nixos_nixos_managing_configuration_doc, example_nixos_nixos_managing_image_building_doc, example_nixos_nixos_managing_impermanence_doc, example_nixos_nixos_managing_installation_doc, example_nixos_nixos_managing_luks_doc, example_nixos_nixos_managing_monitoring_doc, example_nixos_nixos_managing_vm_management_doc [EXTRACTED 1.00]
- **Omanix PR, Conventional Commit, and Breaking-Change Release Pipeline** — example_omanix_readme_flake_customization_rule, example_omanix__github_pull_request_template_doc, example_omanix_contributing_conventional_commits, example_omanix_contributing_breaking_change_policy [EXTRACTED 1.00]
- **Omanix Idle, Stay-Awake, and Session Lock Stack** — example_omanix_docs_idle_two_stage_model, example_omanix_docs_idle_stay_awake, example_omanix_docs_idle_lock_before_sleep, example_omanix_vendor_omanix_shell_plugins_readme_lock_screen [EXTRACTED 1.00]
- **Omanix Single-Shell Plugin Ecosystem** — example_omanix_vendor_omanix_shell_readme_architecture, example_omanix_vendor_omanix_shell_plugins_readme_catalogue, example_omanix_vendor_omanix_shell_plugins_bar_readme_overview, example_omanix_vendor_omanix_shell_plugins_agents_readme_overview, example_omanix_vendor_omanix_shell_plugins_panels_tailscale_readme_overview [EXTRACTED 1.00]
- **ZaneyOS Modular Yazi Plugin Ecosystem** — example_nixos_warp_yazi_modular_config, example_nixos_modules_home_yazi_plugins_compress_yazi_readme_compress_yazi, example_nixos_modules_home_yazi_plugins_full_border_yazi_readme_full_border_yazi, example_nixos_modules_home_yazi_plugins_git_yazi_readme_git_yazi, example_nixos_modules_home_yazi_plugins_smart_filter_yazi_readme_smart_filter_yazi, example_nixos_modules_home_yazi_plugins_yatline_yazi_readme_yatline_yazi, example_nixos_modules_home_yazi_plugins_yatline_githead_yazi_readme_yatline_githead_yazi [EXTRACTED 1.00]
- **ZaneyOS 2.3 to 2.4 Upgrade and Rollback Suite** — example_nixos_modules_src_upgrade_2_3_to_2_4_upgrade_2_3_to_2_4_md, example_nixos_modules_src_upgrade_2_3_to_2_4_es_upgrade_2_3_to_2_4_es_md, example_nixos_modules_src_zaneyos_upgrade_es_zaneyos_upgrade_es_md, example_nixos_modules_src_upgrade_2_3_to_2_4_upgrade_2_3_to_2_4_sh, example_nixos_modules_src_revert_to_2_3 [EXTRACTED 1.00]
- **Declarative Build-Time Config vs Runtime Ephemeral State** — example_omanix_docs_state_layout_ownership_rule, example_omanix_docs_style_theming_guide, example_omanix_docs_style_preview_template, example_omanix_docs_configuration_plymouth_boot_splash [INFERRED 0.85]

## Communities (228 total, 106 thin omitted)

### Community 0 - "Community 0"
Cohesion: 0.07
Nodes (26): build_hourly_precip(), build_output(), ensure_cache_dir(), esc(), fetch_aqi(), fetch_open_meteo(), fetch_place(), format_visibility() (+18 more)

### Community 1 - "Community 1"
Cohesion: 0.05
Nodes (45): Omanix ASCII Brand Logo, Gaming Helpers (Battle.net & RetroArch), Omanix Configuration Guide, omanix Nix Configuration Namespace, Declarative Plymouth Boot Splash, Hyprland Workspace Model (Shared vs Unique Per Monitor), Flake Setup (nixosModules & homeManagerModules), Getting Started Guide (+37 more)

### Community 3 - "Community 3"
Cohesion: 0.09
Nodes (24): apply_style_table(), config_components_separators(), config_line(), config_paragraph(), config_section(), connect_padding(), connect_separator(), get_file_extension() (+16 more)

### Community 4 - "Community 4"
Cohesion: 0.06
Nodes (35): TAG, env, if, needs, permissions, runs-on, steps, tag (+27 more)

### Community 5 - "Community 5"
Cohesion: 0.06
Nodes (31): activation, author, barWidget, aliases, allowMultiple, category, defaults, description (+23 more)

### Community 6 - "Community 6"
Cohesion: 0.12
Nodes (27): childCount(), depthFor(), descriptionTextMatches(), displayRow(), guardHelpers(), guardLine(), guardPrelude(), guardReaderSlot() (+19 more)

### Community 7 - "Community 7"
Cohesion: 0.11
Nodes (20): execArgvFromHints(), glyphFromHints(), historyEntry(), historyRows(), collect(), imageStem(), isChromiumDerived(), isImageTag() (+12 more)

### Community 8 - "Community 8"
Cohesion: 0.07
Nodes (29): runs-on, steps, concurrency, cancel-in-progress, group, environment, needs, runs-on (+21 more)

### Community 9 - "Community 9"
Cohesion: 0.09
Nodes (17): appendPingSample(), averagePingLatency(), bandLabel(), bandSectionTitle(), bandTooltip(), connectionIcon(), decodeIwSsid(), formatBytes() (+9 more)

### Community 10 - "Community 10"
Cohesion: 0.08
Nodes (15): MIT License, illogical-impulse, Quickshell Overview, BRANCH, revert-to-2.3.sh script, upgrade-2.3-to-2.4.sh, Hyprland, install-nixos.sh (+7 more)

### Community 12 - "Community 12"
Cohesion: 0.15
Nodes (21): appendArc(), appendForwardCorner(), appendReverseCorner(), borderBoundary(), borderPaths(), canonicalColor(), canUseNative(), clamp() (+13 more)

### Community 13 - "Community 13"
Cohesion: 0.14
Nodes (21): ageFromBirthYear(), coerceWeekStart(), dateKey(), dayOfYear(), daysInYear(), isoWeek(), isoWeekLiteral(), keyForDate() (+13 more)

### Community 14 - "Community 14"
Cohesion: 0.14
Nodes (16): buildForecastDays(), celsiusToFahrenheit(), countryUsesImperial(), currentIcon(), dayIcon(), iconForCode(), iconForOpenMeteoCode(), isFutureForecastDate() (+8 more)

### Community 15 - "Community 15"
Cohesion: 0.18
Nodes (21): ask_to_put(), bar_option_exists(), bar_widget_default_section(), cmd_defaults(), cmd_move(), cmd_position(), cmd_put(), cmd_set() (+13 more)

### Community 16 - "Community 16"
Cohesion: 0.19
Nodes (18): friendlyDeviceLabel(), friendlyStreamLabel(), isHeadphones(), matchingMprisStreamLabel(), mprisLabelsFor(), mprisPlayerIsProxy(), mprisPlayerLabel(), nodeLabel() (+10 more)

### Community 17 - "Community 17"
Cohesion: 0.10
Nodes (19): author, barWidget, allowMultiple, category, defaults, defaultSection, description, displayName (+11 more)

### Community 18 - "Community 18"
Cohesion: 0.10
Nodes (19): author, barWidget, allowMultiple, category, defaults, defaultSection, description, displayName (+11 more)

### Community 19 - "Community 19"
Cohesion: 0.19
Nodes (16): accountLabel(), cleanDnsName(), displayHostName(), filterIPv4(), filterIPv6(), hasFileSharing(), isMullvadHost(), isMullvadPeer() (+8 more)

### Community 20 - "Community 20"
Cohesion: 0.20
Nodes (16): customModulePath(), customModuleSafeName(), customModuleType(), entriesAfter(), entriesBefore(), entryId(), entryIndex(), entrySettings() (+8 more)

### Community 21 - "Community 21"
Cohesion: 0.21
Nodes (16): addEntry(), cappedEntry(), decodeFileUri(), displayRows(), entryKey(), fileEntryText(), fileName(), filePaths() (+8 more)

### Community 22 - "Community 22"
Cohesion: 0.38
Nodes (17): cleanup_duplicates(), create_backup(), merge_variables(), perform_precheck_analysis(), print_error(), print_failure_banner(), print_header(), print_info() (+9 more)

### Community 23 - "Community 23"
Cohesion: 0.20
Nodes (13): bluetoothSinkMatchesDevice(), cloneMap(), deviceLabel(), deviceLists(), hasHumanName(), isAddressLike(), isUuidLike(), nodeProps() (+5 more)

### Community 24 - "Community 24"
Cohesion: 0.16
Nodes (11): canCycleSource(), hasMetadata(), labelFor(), nodeProps(), osdMessage(), playerAppLabel(), playerHasPlaybackStream(), rawStreamLabel() (+3 more)

### Community 25 - "Community 25"
Cohesion: 0.12
Nodes (16): author, barWidget, allowMultiple, category, description, displayName, description, entryPoints (+8 more)

### Community 26 - "Community 26"
Cohesion: 0.12
Nodes (16): author, barWidget, allowMultiple, category, description, displayName, description, entryPoints (+8 more)

### Community 27 - "Community 27"
Cohesion: 0.12
Nodes (15): author, barWidget, allowMultiple, category, description, displayName, settingsForm, description (+7 more)

### Community 28 - "Community 28"
Cohesion: 0.15
Nodes (8): compress.yazi, full-border.yazi, git.yazi, smart-filter.yazi, githead.yazi, yatline-githead.yazi, yatline.yazi, Yazi Modular Configuration

### Community 29 - "Community 29"
Cohesion: 0.13
Nodes (14): author, barWidget, allowMultiple, category, description, displayName, description, entryPoints (+6 more)

### Community 30 - "Community 30"
Cohesion: 0.13
Nodes (14): author, barWidget, allowMultiple, category, description, displayName, description, entryPoints (+6 more)

### Community 31 - "Community 31"
Cohesion: 0.13
Nodes (14): author, barWidget, allowMultiple, category, description, displayName, description, entryPoints (+6 more)

### Community 32 - "Community 32"
Cohesion: 0.13
Nodes (14): author, barWidget, allowMultiple, category, description, displayName, description, entryPoints (+6 more)

### Community 33 - "Community 33"
Cohesion: 0.13
Nodes (14): author, barWidget, allowMultiple, category, description, displayName, description, entryPoints (+6 more)

### Community 34 - "Community 34"
Cohesion: 0.13
Nodes (14): author, barWidget, allowMultiple, category, description, displayName, description, entryPoints (+6 more)

### Community 35 - "Community 35"
Cohesion: 0.13
Nodes (14): author, barWidget, allowMultiple, category, description, displayName, description, entryPoints (+6 more)

### Community 36 - "Community 36"
Cohesion: 0.34
Nodes (13): active_window_size(), bindd(), bindm(), chord(), direction(), dispatch_cmd(), exec_cmd(), normalize_key() (+5 more)

### Community 37 - "Community 37"
Cohesion: 0.14
Nodes (13): runs-on, steps, GITHUB_TOKEN, jobs, conventional-title, name, on, pull_request_target (+5 more)

### Community 38 - "Community 38"
Cohesion: 0.15
Nodes (12): runs-on, steps, jobs, flake-check, name, on, pull_request, push (+4 more)

### Community 39 - "Community 39"
Cohesion: 0.32
Nodes (12): app_streams(), dmi_matches(), easyeffects_running(), move_apps_to(), omanix-audio-tuning.sh script, sink_matching(), sku_matches(), tuned_hardware_sink() (+4 more)

### Community 40 - "Community 40"
Cohesion: 0.36
Nodes (11): active_workspace(), focused_monitor_geo(), freeze_screen(), geo_at_cursor(), get_rectangles(), monitor_rects(), pick(), resolve_rect_at() (+3 more)

### Community 41 - "Community 41"
Cohesion: 0.15
Nodes (12): author, description, entryPoints, service, id, keepLoaded, kinds, name (+4 more)

### Community 42 - "Community 42"
Cohesion: 0.15
Nodes (12): author, description, entryPoints, service, id, keepLoaded, kinds, name (+4 more)

### Community 43 - "Community 43"
Cohesion: 0.36
Nodes (11): allTermsMatch(), entryAcronym(), entryName(), entrySearchText(), entrySortKey(), fuzzyScore(), keywordText(), sortedEntries() (+3 more)

### Community 45 - "Community 45"
Cohesion: 0.30
Nodes (11): cmd_install(), cmd_play(), cmd_remove(), die(), GAMEID, PROTONPATH, require_runtime(), omanix-gaming-battlenet.sh script (+3 more)

### Community 46 - "Community 46"
Cohesion: 0.33
Nodes (11): append_unique(), audio_process_blocked_on_usb(), clear_usb_audio_defaults(), recover_stuck_usb_audio(), reset_usb_audio_device(), restart_audio_services(), omanix-restart-audio.sh script, stuck_usb_audio_devices() (+3 more)

### Community 47 - "Community 47"
Cohesion: 0.33
Nodes (10): detect_vm(), ensure_build_memory(), get_build_flags(), PATH, print_error(), print_failure_banner(), print_header(), print_success_banner() (+2 more)

### Community 48 - "Community 48"
Cohesion: 0.33
Nodes (10): detect_vm(), ensure_build_memory(), get_build_flags(), PATH, print_error(), print_failure_banner(), print_header(), print_success_banner() (+2 more)

### Community 49 - "Community 49"
Cohesion: 0.25
Nodes (5): cleanup_temp_dir(), find_archive_command(), find_command_name(), is_command_available(), notify()

### Community 50 - "Community 50"
Cohesion: 0.40
Nodes (10): apply_waybar_variant(), refresh_waybar(), scale_off(), scale_on(), scale_other_monitors_off(), scale_other_monitors_on(), set_monitor_scale(), set_pointer_feel() (+2 more)

### Community 51 - "Community 51"
Cohesion: 0.36
Nodes (10): copy_to_clipboard(), main(), media_type(), menu_file(), menu_select(), output_path(), omanix-transcode.sh script, transcode_picture() (+2 more)

### Community 52 - "Community 52"
Cohesion: 0.18
Nodes (10): author, description, entryPoints, overlay, id, keepLoaded, kinds, name (+2 more)

### Community 53 - "Community 53"
Cohesion: 0.18
Nodes (10): author, description, entryPoints, overlay, id, keepLoaded, kinds, name (+2 more)

### Community 54 - "Community 54"
Cohesion: 0.18
Nodes (10): author, description, entryPoints, overlay, id, keepLoaded, kinds, name (+2 more)

### Community 55 - "Community 55"
Cohesion: 0.18
Nodes (10): author, description, entryPoints, service, id, keepLoaded, kinds, name (+2 more)

### Community 56 - "Community 56"
Cohesion: 0.27
Nodes (9): defaultStatus(), fileExtension(), fileGlyph(), fileKind(), fileMeta(), formatBytes(), parseStatus(), relativeTime() (+1 more)

### Community 57 - "Community 57"
Cohesion: 0.18
Nodes (10): author, description, entryPoints, overlay, id, keepLoaded, kinds, name (+2 more)

### Community 58 - "Community 58"
Cohesion: 0.18
Nodes (10): author, description, entryPoints, service, id, keepLoaded, kinds, name (+2 more)

### Community 59 - "Community 59"
Cohesion: 0.33
Nodes (6): screenrecording_active(), omanix-cmd-screenrecord.sh script, start_screenrecording(), stop_screenrecording(), toggle_screenrecording_indicator(), omanix-cmd-screenshot.sh script

### Community 60 - "Community 60"
Cohesion: 0.38
Nodes (8): perform_comparison(), print_error(), print_header(), print_info(), print_success(), print_warning(), compare-zaneyos-config.sh script, show_usage()

### Community 61 - "Community 61"
Cohesion: 0.20
Nodes (4): NixOS Anti-Patterns Guide, Impermanence / Ephemeral Root Guide, environment.persistence (/persist bind mounts via nix-community/impermanence), Ephemeral Root Strategies (tmpfs root, btrfs rollback-to-blank, ZFS rollback-to-blank)

### Community 62 - "Community 62"
Cohesion: 0.24
Nodes (8): Omanix Pull Request Template, Omanix ASCII/Block Branding Icon, Omanix Conventional Commits & release-please Automation, Omanix Contributing Guide, Omanix Declarative Theme System (lib/themes.nix), Omanix README, Omanix (NixOS Port of Omarchy Quattro), Omanix Unified Quickshell Shell

### Community 63 - "Community 63"
Cohesion: 0.40
Nodes (9): refresh_tmux_clients(), set_tmux_environment(), omanix-theme-set-tmux.sh script, signal_tmux_panes(), sync_colorfgbg(), sync_tmux_pane_colors(), sync_tmux_window_style(), theme_color() (+1 more)

### Community 64 - "Community 64"
Cohesion: 0.20
Nodes (9): author, description, entryPoints, service, id, kinds, name, schemaVersion (+1 more)

### Community 65 - "Community 65"
Cohesion: 0.20
Nodes (9): author, description, entryPoints, bar, id, kinds, name, schemaVersion (+1 more)

### Community 66 - "Community 66"
Cohesion: 0.20
Nodes (9): author, description, entryPoints, panel, id, kinds, name, schemaVersion (+1 more)

### Community 67 - "Community 67"
Cohesion: 0.40
Nodes (7): filteredPosition(), firstMatchingIndex(), itemMatches(), labelForPath(), nameForPath(), nextSelectedIndexForFilter(), selectedFilteredPosition()

### Community 68 - "Community 68"
Cohesion: 0.20
Nodes (9): description, entryPoints, panel, id, keepLoaded, kinds, name, schemaVersion (+1 more)

### Community 69 - "Community 69"
Cohesion: 0.20
Nodes (9): author, description, entryPoints, panel, id, kinds, name, schemaVersion (+1 more)

### Community 70 - "Community 70"
Cohesion: 0.31
Nodes (7): batteryFraction(), batteryIcon(), chargeThresholdActive(), clampIndex(), modeLabel(), parseProfiles(), selectProfileIndex()

### Community 71 - "Community 71"
Cohesion: 0.20
Nodes (9): author, description, entryPoints, panel, id, kinds, name, schemaVersion (+1 more)

### Community 72 - "Community 72"
Cohesion: 0.20
Nodes (9): author, description, entryPoints, panel, id, kinds, name, schemaVersion (+1 more)

### Community 73 - "Community 73"
Cohesion: 0.20
Nodes (9): author, description, entryPoints, service, id, kinds, name, schemaVersion (+1 more)

### Community 74 - "Community 74"
Cohesion: 0.20
Nodes (9): author, description, entryPoints, service, id, kinds, name, schemaVersion (+1 more)

### Community 75 - "Community 75"
Cohesion: 0.42
Nodes (8): find_stash_ref_by_oid(), print_error(), print_header(), print_info(), print_success(), print_warning(), noctalia-v5-finalize.sh script, show_usage()

### Community 76 - "Community 76"
Cohesion: 0.39
Nodes (5): availableScales(), cleanScale(), gcd(), matchingScaleIndex(), normalizeScale()

### Community 77 - "Community 77"
Cohesion: 0.46
Nodes (7): cleanup(), error(), info(), loading(), fix-emacs-iedit.sh script, success(), warn()

### Community 78 - "Community 78"
Cohesion: 0.50
Nodes (7): action_volume(), icon(), notify_mute(), print_error(), select_output(), send_notification(), volume-control.sh script

### Community 79 - "Community 79"
Cohesion: 0.46
Nodes (7): print_error(), print_header(), print_info(), print_success(), print_warning(), noctalia-v5-prepare.sh script, show_usage()

### Community 80 - "Community 80"
Cohesion: 0.29
Nodes (7): ZaneyOS 2.3-to-2.4 Automated Upgrade Script (upgrade-2.3-to-2.4.sh), ZaneyOS Upgrade Procedure, NixOS VM Management & Deployment Guide, nixos-rebuild Commands and Generations Rollback, ZaneyOS Command Line Utility (zcli v1.0.2) Guide, zcli Doom Emacs Management (install, status, remove, update), zcli (ZaneyOS CLI)

### Community 81 - "Community 81"
Cohesion: 0.46
Nodes (7): backlight_brightness(), ddc_display_number(), ddc_get(), ddc_set(), monitor_is_internal(), omanix-brightness-display.sh script, use_ddc_display()

### Community 82 - "Community 82"
Cohesion: 0.46
Nodes (7): clean_scale(), focused_monitor_scale(), normalize_scale(), scale_from_current(), set_scale(), omanix-hyprland-monitor-scaling.sh script, usage()

### Community 83 - "Community 83"
Cohesion: 0.46
Nodes (7): build_keymap_cache(), dynamic_bindings(), lookup_keycode_cached(), output_keybindings(), parse_bindings(), parse_keycodes(), omanix-menu-keybindings.sh script

### Community 84 - "Community 84"
Cohesion: 0.46
Nodes (7): alias_theme_color(), mix_color(), parse_colors_file(), resolve_theme_colors(), resolve_theme_mode(), omanix-theme-color.sh script, usage()

### Community 85 - "Community 85"
Cohesion: 0.32
Nodes (3): destroy(), destroyAll(), ids()

### Community 86 - "Community 86"
Cohesion: 0.48
Nodes (5): bubble_up(), fetch(), match(), propagate_down(), root()

### Community 87 - "Community 87"
Cohesion: 0.33
Nodes (7): NixOS Configuration Guide, NixOS Flakes Architecture (flake.nix, flake.lock, specialArgs), NixOS Module System (options, config, lib.mkIf/mkDefault/mkForce/mkMerge), Nixpkgs Supply-Chain Variants (nixpkgs-weekly cooldown & Determinate Secure Packages), Nixpkgs Overlays (final vs prev), NixOS Secret Management (agenix and sops-nix), Systemd Timer Edge-Triggered Telegram Alerter

### Community 88 - "Community 88"
Cohesion: 0.33
Nodes (6): NixOS Monitoring & Telegram Alerts Guide, Host Health Check Signals (Btrfs, Disk, QEMU/microVM, Systemd, NVMe SMART, OOM, Kernel), Declarative Atomic Generations Model, Execution Context Setup Matrix (Setups A-F), mcp-nixos MCP Server, nixos-managing Skill

### Community 89 - "Community 89"
Cohesion: 0.38
Nodes (4): gtk_font_pt(), set_base_size(), omanix-display-text-size.sh script, usage()

### Community 90 - "Community 90"
Cohesion: 0.52
Nodes (6): exit_screensaver(), mouse_report_off(), mouse_report_on(), screensaver_in_focus(), omanix-screensaver.sh script, wait_for_terminal_resize()

### Community 91 - "Community 91"
Cohesion: 0.62
Nodes (6): apply_state(), notify(), print_idle_state(), print_status(), omanix-toggle-idle.sh script, stay_awake_enabled()

### Community 93 - "Community 93"
Cohesion: 0.73
Nodes (5): parse_animation(), parse_curve(), split_csv(), to_boolean(), trim()

### Community 94 - "Community 94"
Cohesion: 0.60
Nodes (5): get_brightness(), get_icon(), print_error(), send_notification(), brightness-control.sh script

### Community 96 - "Community 96"
Cohesion: 0.40
Nodes (6): NixOS Disk Image Builders (diskoImages, nixos-generators, nixos-rebuild build-image), disko Declarative Disk Partitioning, NixOS Installation Guide, hardware-configuration.nix (nixos-generate-config), nixos-anywhere Remote kexec Installer, NixOS Remote Deployment Tools (nixos-rebuild --target-host, deploy-rs, colmena, nixos-anywhere)

### Community 97 - "Community 97"
Cohesion: 0.67
Nodes (5): agent_bin(), agent_flags(), agent_option(), is_agent(), omanix-agent.sh script

### Community 98 - "Community 98"
Cohesion: 0.60
Nodes (5): cmd_present(), contrast(), fallback(), omanix-bar-text-color.sh script, valid_hex()

### Community 99 - "Community 99"
Cohesion: 0.60
Nodes (5): hypr_exec(), hypr_focus_monitor(), omanix-launch-screensaver.sh script, usage(), wait_for_screensaver_window()

### Community 100 - "Community 100"
Cohesion: 0.60
Nodes (5): drain_pending_thumbnails(), generate_thumbnail(), omanix-menu-images.sh script, thumbnail_for(), usage()

### Community 101 - "Community 101"
Cohesion: 0.60
Nodes (5): claim(), notify_open(), process_staging(), run_once(), omanix-tailscale-receive.sh script

### Community 102 - "Community 102"
Cohesion: 0.60
Nodes (5): entryId(), itemNamed(), layoutHasWidget(), ownedByOmanix(), text()

### Community 104 - "Community 104"
Cohesion: 0.60
Nodes (5): desktop_id_for_file(), desktop_matches(), is_hidden_desktop_file(), scan_dir(), hidden-entries.sh script

### Community 105 - "Community 105"
Cohesion: 0.70
Nodes (3): parse_rule_shorthand(), parse_scalar(), trim()

### Community 106 - "Community 106"
Cohesion: 0.60
Nodes (3): get_cpu_frequency(), get_temperature_icon(), cpu-temp.sh script

### Community 107 - "Community 107"
Cohesion: 0.70
Nodes (4): omanix-toggle-sunshine.sh script, show_status(), sunshine_off(), sunshine_on()

### Community 108 - "Community 108"
Cohesion: 0.70
Nodes (4): known_flag(), parse_omanix_option(), omanix-notification-send.sh script, usage()

### Community 109 - "Community 109"
Cohesion: 0.40
Nodes (4): bootstrap-sha, include-component-in-tag, packages, $schema

### Community 110 - "Community 110"
Cohesion: 0.60
Nodes (3): filterEmojis(), keywordText(), normalizedQuery()

### Community 111 - "Community 111"
Cohesion: 0.50
Nodes (3): agents.md Convention, nixos-managing Skill, nixos-managing/SKILL.md

### Community 113 - "Community 113"
Cohesion: 0.83
Nodes (3): exec_once(), run_startup_commands(), shell_quote()

### Community 114 - "Community 114"
Cohesion: 0.50
Nodes (4): Cross-Architecture Builds (boot.binfmt.emulatedSystems / remote builders), NixOS Image Building Guide, NixOS Custom Installer ISO (system.build.isoImage), QEMU VM Local Testing (nixos-rebuild build-vm / virtualisation.vmVariant)

### Community 115 - "Community 115"
Cohesion: 0.67
Nodes (4): LUKS Full-Disk Encryption Guide, Systemd-in-Initrd Remote SSH Unlock (port 2222), Tailscale VPN-in-Initrd Remote Unlock, LUKS Keyslot & Unattended Unlock (TPM2, FIDO2, Keyfile)

### Community 117 - "Community 117"
Cohesion: 0.83
Nodes (3): omanix-audio-output-volume.sh script, volume_muted(), volume_percent()

### Community 118 - "Community 118"
Cohesion: 0.83
Nodes (3): reapply(), set_dns(), omanix-dns.sh script

### Community 119 - "Community 119"
Cohesion: 0.83
Nodes (3): freq_to_band(), omanix-network-band.sh script, tok_for()

### Community 121 - "Community 121"
Cohesion: 0.83
Nodes (3): emit(), ping_to(), omanix-network-status.sh script

### Community 122 - "Community 122"
Cohesion: 0.83
Nodes (3): has(), pick(), omanix-powerprofiles-set.sh script

### Community 123 - "Community 123"
Cohesion: 0.83
Nodes (3): relock_session(), omanix-restart-shell.sh script, shell_instance_running()

### Community 124 - "Community 124"
Cohesion: 0.83
Nodes (3): emit(), read_cpu(), omanix-system-stats.sh script

### Community 125 - "Community 125"
Cohesion: 0.83
Nodes (3): omanix-theme-set-claude.sh script, usage(), write_setting_theme()

### Community 126 - "Community 126"
Cohesion: 0.83
Nodes (3): omanix-theme-set-pi.sh script, usage(), write_setting_theme()

### Community 128 - "Community 128"
Cohesion: 0.83
Nodes (3): emit_image(), emit_text(), capture.sh script

### Community 129 - "Community 129"
Cohesion: 0.83
Nodes (3): clamp(), iconFor(), stateForShow()

### Community 131 - "Community 131"
Cohesion: 0.83
Nodes (3): batteryPercentage(), isDischarging(), shouldWarnLowBattery()

### Community 137 - "Community 137"
Cohesion: 0.67
Nodes (3): run-workflow Skill, Stateful Multi-Turn Workflow Agents, Workflow Orchestration Primitives (agent, parallel, pipeline, phase, log, trajectory, call_tool)

## Knowledge Gaps
- **60 isolated node(s):** `PATH`, `PATH`, `DBUS_SESSION_BUS_ADDRESS`, `DBUS_SESSION_BUS_ADDRESS`, `BRANCH` (+55 more)
  These have ≤1 connection - possible missing edges or undocumented components. (Counts symbols only; 749 node(s) total have ≤1 connection when file, concept and rationale nodes are included.)
- **106 thin communities (<3 nodes) omitted from report** — run `graphify query` to explore isolated nodes.

## Suggested Questions
_Questions this graph is uniquely positioned to answer:_

- **Why does `nixos-managing Skill` connect `Community 88` to `Community 96`, `Community 80`, `Community 114`, `Community 115`, `Community 87`, `Community 61`?**
  _High betweenness centrality (0.001) - this node is a cross-community bridge._
- **Are the 2 inferred relationships involving `scan()` (e.g. with `.discover_account()` and `.usage()`) actually correct?**
  _`scan()` has 2 INFERRED edges - model-reasoned connections that need verification._
- **What connects `PATH`, `PATH`, `DBUS_SESSION_BUS_ADDRESS` to the rest of the system?**
  _60 weakly-connected nodes found - possible documentation gaps or missing edges._
- **Should `Community 0` be split into smaller, more focused modules?**
  _Cohesion score 0.06765935214211076 - nodes in this community are weakly interconnected._
- **Why does `NixOS Configuration Guide` connect `Community 87` to `Community 88`?**
  _High betweenness centrality (0.000) - this node is a cross-community bridge._
- **Should `Community 1` be split into smaller, more focused modules?**
  _Cohesion score 0.04698581560283688 - nodes in this community are weakly interconnected._
- **Why does `NixOS Flakes Architecture (flake.nix, flake.lock, specialArgs)` connect `Community 87` to `Community 62`?**
  _High betweenness centrality (0.000) - this node is a cross-community bridge._