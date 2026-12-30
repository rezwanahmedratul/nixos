common: let
  inherit (common) pkgs quickshellPkg shellRoot mkCheck;
in
  mkCheck "quickshell-lint" ''
    set -euo pipefail
        # 1. Verify wrapped quickshell wrapper paths (qtimageformats, qtwayland; qt5compat removed)
        test -x "${quickshellPkg}/bin/quickshell"
        test -x "${quickshellPkg}/bin/qs"
        for bin in quickshell qs; do
          wrapper="${quickshellPkg}/bin/$bin"
          grep -q "${pkgs.qt6.qtimageformats}/lib/qt-6/plugins" "$wrapper"
          grep -q "${pkgs.qt6.qtwayland}/lib/qt-6/plugins" "$wrapper"
          grep -q "${pkgs.qt6.qtwayland}/lib/qt-6/qml" "$wrapper"
          ! grep -q "qt5compat" "$wrapper"
        done

        # 2. Verify Desktop Shell package layout and absence of forbidden Omanix artifacts
        test -f "${shellRoot}/shell.qml"
        test -d "${shellRoot}/services"
        test -d "${shellRoot}/modules"
        test -d "${shellRoot}/components"
        # Derive service & module file checks directly from qmldir manifests
        verify_qmldir() {
          local dir="$1"
          test -f "$dir/qmldir"
          local count=0
          while read -r f; do
            test -f "$dir/$f" || { echo "FAIL: $dir/qmldir references missing file $f" >&2; exit 1; }
            count=$((count + 1))
          done < <(awk '$1 == "singleton" { print $4 } $1 != "module" && $1 != "singleton" && NF >= 3 { print $3 }' "$dir/qmldir")
          test "$count" -gt 0 || { echo "FAIL: $dir/qmldir declares zero QML files" >&2; exit 1; }
        }
        verify_qmldir "${shellRoot}/services"
        verify_qmldir "${shellRoot}/services/internal"
        verify_qmldir "${shellRoot}/modules"
        test ! -e "${shellRoot}/services/BarService.qml"
        test ! -e "${shellRoot}/modules/ScreenCorners.qml"
        test -f "${shellRoot}/components/MaterialSymbol.qml"
        mapfile -t module_dirs < <(find "${shellRoot}/modules" -mindepth 2 -name qmldir -printf '%h\n' | sort)
        test "''${#module_dirs[@]}" -gt 0 || { echo "FAIL: no module subdirs with qmldir found" >&2; exit 1; }
        for mdir in "''${module_dirs[@]}"; do
          verify_qmldir "$mdir"
        done
        test -f "${shellRoot}/services/internal/ThemePalette.js"
        test ! -e "${shellRoot}/services/internal/LockSystemBridge.qml"
        test ! -e "${shellRoot}/services/LockService.qml"
        test ! -e "${shellRoot}/modules/LockView.qml"
        test -f "${shellRoot}/services/internal/RuntimeState.qml"
        test -f "${shellRoot}/services/internal/PathHelpers.js"
        test -f "${shellRoot}/services/internal/SettingsSchema.js"
        test ! -e "${shellRoot}/services/internal/HyprlandOverrideWriter.js"
        test ! -e "${shellRoot}/modules/SettingsWindow.qml"
        test -f "${shellRoot}/services/internal/NetworkHelpers.js"
        test -f "${shellRoot}/services/internal/HotspotHelpers.js"
        test -f "${shellRoot}/modules/KeybindsParser.js"
        test -f "${shellRoot}/services/AudioService.qml"
        test -f "${shellRoot}/services/NetworkService.qml"
        test -f "${shellRoot}/services/HotspotService.qml"
        test -f "${shellRoot}/modules/menus/HotspotMenu.qml"
        test -f "${shellRoot}/services/ClipboardService.qml"
        test ! -e "${shellRoot}/services/SystemStatusService.qml"
        test -f "${shellRoot}/modules/KeybindsFallback.js"
        test ! -e "${shellRoot}/services/PluginRegistry.qml"

        if grep -rnE 'PluginRegistry|OMANIX_PATH|colors\.toml|Qt5Compat' "${shellRoot}"; then
          echo "FAIL: Forbidden legacy reference or Qt5Compat import found in ${shellRoot}" >&2
          exit 1
        fi

        # Guard against QML on<Capital> reserved signal-handler property collisions
        if grep -rnE '\bproperty\s+[^;:\n]+\s+on[A-Z][A-Za-z0-9_]*\b' "${shellRoot}"; then
          echo "FAIL: Found QML property starting with on<Capital>" >&2
          exit 1
        fi

        # Focused contract checks against T1 (#38) and T5 (#44) regressions
        grep -q 'toastWindow\.showProgress' "${shellRoot}/modules/NotificationToasts.qml"
        grep -q 'toastWindow\.isTargetScreen' "${shellRoot}/modules/NotificationToasts.qml"
        grep -q 'isFullscreenSuppressed' "${shellRoot}/modules/NotificationToasts.qml"
        grep -q 'bodyMarkupSupported: true' "${shellRoot}/services/NotificationService.qml"
        grep -q 'NotificationMarkup\.js' "${shellRoot}/services/NotificationService.qml"
        grep -q 'NotificationSecurity\.js' "${shellRoot}/services/NotificationService.qml"
        grep -q 'NotificationDetect\.js' "${shellRoot}/services/NotificationService.qml"
        grep -q 'NotificationLayout\.js' "${shellRoot}/services/NotificationService.qml"
        grep -q 'NotificationLogic\.js' "${shellRoot}/services/NotificationService.qml"
        grep -q 'groupHistoryByBucket' "${shellRoot}/modules/controlcenter/NotificationsSection.qml"
        if grep -q 'onWeatherFahrenheitChanged' "${shellRoot}/services/WeatherService.qml"; then
          echo "FAIL: Dead SettingsService connection found in WeatherService.qml" >&2
          exit 1
        fi
        if grep -q '/home/ratul/' "${shellRoot}/modules/CaptureOverlay.qml"; then
          echo "FAIL: Hardcoded local path found in CaptureOverlay.qml" >&2
          exit 1
        fi

        # 3. Run qmllint across all QML files in the Desktop Shell package
        export HOME="$TMPDIR/home"
        export XDG_STATE_HOME="$TMPDIR/state"
        export XDG_RUNTIME_DIR="$TMPDIR/runtime"
        export LC_ALL="C.UTF-8"
        mkdir -p "$HOME" "$XDG_STATE_HOME" "$XDG_RUNTIME_DIR"

        mapfile -t qml_files < <(find "${shellRoot}" -name '*.qml' | sort)
        test "''${#qml_files[@]}" -gt 0

        include_args=()
        for mdir in "''${module_dirs[@]}"; do
          include_args+=(-I "$mdir")
        done

        lint_out="$(
          qmllint \
            --uncreatable-type disable \
            -I "${shellRoot}" \
            -I "${shellRoot}/services" \
            -I "${shellRoot}/services/internal" \
            -I "${shellRoot}/modules" \
            "''${include_args[@]}" \
            -I "${shellRoot}/components" \
            -I "${pkgs.quickshell}/lib/qt-6/qml" \
            -I "${pkgs.qt6.qtdeclarative}/lib/qt-6/qml" \
            -I "${pkgs.qt6.qtwayland}/lib/qt-6/qml" \
            "''${qml_files[@]}" 2>&1
        )"
        # Narrowly filter known upstream Quickshell qmltypes limitations while
        # keeping all other qmllint diagnostics strictly blocking:
        # 1. UntypedObjectModel exposes `.values` at runtime, missing in qmltypes.
        # 2. Quickshell.Bluetooth omits BluetoothAdapter from declarative qmltypes.
        # Filter the 3-line block (header, source line, caret line) for each match.
        filtered_lint_out="$(
          printf '%s\n' "$lint_out" | awk '
            skip > 0 { skip--; next }
            /^Warning: .*Member "values" not found on type "UntypedObjectModel" \[missing-property\]$/ { skip = 2; next }
            /^Warning: .*Type "BluetoothAdapter" of property "defaultAdapter" not found\..*\[unresolved-type\]$/ { skip = 2; next }
            { print }
          '
        )"
        if printf '%s\n' "$filtered_lint_out" | grep -qE '^(Warning|Error|Info):'; then
          printf '%s\n' "$filtered_lint_out" >&2
          echo "FAIL: qmllint reported diagnostics" >&2
          exit 1
        fi

    touch $out
  ''
