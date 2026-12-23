common: let
  inherit (common) pkgs quickshellPkg shellRoot mkCheck;
in
  mkCheck "quickshell-lint" ''
    set -euo pipefail
        # 1. Verify wrapped quickshell wrapper paths (qtimageformats, qtwayland, qt5compat)
        test -x "${quickshellPkg}/bin/quickshell"
        test -x "${quickshellPkg}/bin/qs"
        for bin in quickshell qs; do
          wrapper="${quickshellPkg}/bin/$bin"
          grep -q "${pkgs.qt6.qtimageformats}/lib/qt-6/plugins" "$wrapper"
          grep -q "${pkgs.qt6.qtwayland}/lib/qt-6/plugins" "$wrapper"
          grep -q "${pkgs.qt6.qt5compat}/lib/qt-6/qml" "$wrapper"
          grep -q "${pkgs.qt6.qtwayland}/lib/qt-6/qml" "$wrapper"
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
        for subdir in controlcenter launcher wallpaper overview topbar menus menus/wifi settings media widgets; do
          test -d "${shellRoot}/modules/$subdir"
          verify_qmldir "${shellRoot}/modules/$subdir"
        done
        test -f "${shellRoot}/services/internal/ThemePalette.js"
        test ! -e "${shellRoot}/services/internal/LockSystemBridge.qml"
        test ! -e "${shellRoot}/services/LockService.qml"
        test ! -e "${shellRoot}/modules/LockView.qml"
        test -f "${shellRoot}/services/internal/RuntimeState.qml"
        test -f "${shellRoot}/services/internal/PathHelpers.js"
        test -f "${shellRoot}/services/internal/SettingsSchema.js"
        test -f "${shellRoot}/services/internal/HyprlandOverrideWriter.js"
        test -f "${shellRoot}/services/internal/NetworkHelpers.js"
        test -f "${shellRoot}/modules/KeybindsParser.js"
        test -f "${shellRoot}/services/AudioService.qml"
        test -f "${shellRoot}/services/NetworkService.qml"
        test -f "${shellRoot}/services/ClipboardService.qml"
        test ! -e "${shellRoot}/services/SystemStatusService.qml"
        test -f "${shellRoot}/modules/KeybindsFallback.js"
        test ! -e "${shellRoot}/services/PluginRegistry.qml"

        if grep -rnE 'PluginRegistry|OMANIX_PATH|colors\.toml' "${shellRoot}"; then
          echo "FAIL: Forbidden Omanix legacy reference found in ${shellRoot}" >&2
          exit 1
        fi

        # Guard against QML on<Capital> reserved signal-handler property collisions
        if grep -rnE '\bproperty\s+[^;:\n]+\s+on[A-Z][A-Za-z0-9_]*\b' "${shellRoot}"; then
          echo "FAIL: Found QML property starting with on<Capital>" >&2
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

        lint_out="$(
          qmllint \
            --uncreatable-type disable \
            -I "${shellRoot}" \
            -I "${shellRoot}/services" \
            -I "${shellRoot}/services/internal" \
            -I "${shellRoot}/modules" \
            -I "${shellRoot}/modules/controlcenter" \
            -I "${shellRoot}/modules/launcher" \
            -I "${shellRoot}/modules/wallpaper" \
            -I "${shellRoot}/modules/overview" \
            -I "${shellRoot}/modules/topbar" \
            -I "${shellRoot}/modules/menus" \
            -I "${shellRoot}/modules/menus/wifi" \
            -I "${shellRoot}/modules/settings" \
            -I "${shellRoot}/modules/media" \
            -I "${shellRoot}/modules/widgets" \
            -I "${shellRoot}/components" \
            -I "${pkgs.quickshell}/lib/qt-6/qml" \
            -I "${pkgs.qt6.qtdeclarative}/lib/qt-6/qml" \
            -I "${pkgs.qt6.qt5compat}/lib/qt-6/qml" \
            -I "${pkgs.qt6.qtwayland}/lib/qt-6/qml" \
            "''${qml_files[@]}" 2>&1
        )"
        if printf '%s\n' "$lint_out" | grep -qE '^(Warning|Error|Info):'; then
          printf '%s\n' "$lint_out" >&2
          echo "FAIL: qmllint reported diagnostics" >&2
          exit 1
        fi

    touch $out
  ''
