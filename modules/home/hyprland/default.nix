{
  config,
  lib,
  pkgs,
  ...
}: let
  stateLib = import ../../../lib/state.nix {inherit lib;};
  toLua = lib.generators.toLua {};
  hostCtx = config.desktop.host;
  hyprCfg = hostCtx.hyprland;
  hardwareProfile = hostCtx.hardware.profile;
  softwareRender = hostCtx.hardware.vm.softwareRender;
  noHardwareCursors = hostCtx.hardware.gpu.noHardwareCursors;
  defaultTerminal = hostCtx.terminal.default;

  detectSoftwareRender = pkgs.writeShellApplication {
    name = "nixos-detect-software-render";
    runtimeInputs = [
      pkgs.coreutils
      pkgs.python3
    ];
    text = ''
      # Exit 0 when the session renders on CPU (llvmpipe/softpipe/swrast/software
      # rasterizer) or no DRM device exists; exit 1 when backed by a hardware GPU;
      # exit 2 when the renderer cannot be queried yet.
      set -u

      is_sw_name() {
        local lower
        lower=$(printf '%s' "$1" | tr '[:upper:]' '[:lower:]')
        case "$lower" in
          *llvmpipe* | *softpipe* | *"software rasterizer"* | *swrast*)
            return 0
            ;;
        esac
        return 1
      }

      if [[ -n "''${NIXOS_GL_RENDERER:-}" ]]; then
        [[ "''${1:-}" == "--print" ]] && printf '%s\n' "$NIXOS_GL_RENDERER"
        is_sw_name "$NIXOS_GL_RENDERER"
        exit $?
      fi

      if [[ "''${LIBGL_ALWAYS_SOFTWARE:-}" == "1" ]]; then
        [[ "''${1:-}" == "--print" ]] && printf 'llvmpipe (env)\n'
        exit 0
      fi

      has_drm_devices() {
        local entry
        for entry in "$drm_dir"/*; do
          [[ -e "$entry" ]] && return 0
        done
        return 1
      }

      drm_dir="''${NIXOS_DRM_DEV_DIR:-/dev/dri}"
      if [[ "''${WLR_RENDERER_ALLOW_SOFTWARE:-}" == "1" ]] && ! has_drm_devices; then
        [[ "''${1:-}" == "--print" ]] && printf 'llvmpipe (env)\n'
        exit 0
      fi
      if ! has_drm_devices; then
        [[ "''${1:-}" == "--print" ]] && printf 'no-drm-device\n'
        exit 0
      fi

      exec python3 - "$drm_dir" "''${1:-}" <<'PYEOF'
      import ctypes
      import glob
      import os
      import re
      import sys

      SOFTWARE_RENDERERS = ("llvmpipe", "softpipe", "software rasterizer", "swrast")
      EGL_PLATFORM_GBM_KHR = 0x31D7
      EGL_OPENGL_ES_API = 0x30A0
      EGL_CONTEXT_MAJOR_VERSION = 0x3098
      EGL_NONE = 0x3038
      GL_RENDERER = 0x1F01

      def node_num(p):
          m = re.search(r"(\d+)$", os.path.basename(p))
          return int(m.group(1)) if m else 10**9

      def pick_node(drm_dir):
          runtime = os.environ.get("XDG_RUNTIME_DIR")
          sig = os.environ.get("HYPRLAND_INSTANCE_SIGNATURE")
          nodes = None
          if runtime and sig:
              try:
                  with open(f"{runtime}/hypr/{sig}/hyprland.lock") as fh:
                      pid = int(fh.readline())
                  found = []
                  for fd in os.listdir(f"/proc/{pid}/fd"):
                      try:
                          target = os.readlink(f"/proc/{pid}/fd/{fd}")
                      except OSError:
                          continue
                      if target.startswith("/dev/dri/"):
                          found.append(target)
                  nodes = found
              except (OSError, ValueError):
                  return None
          if nodes is None:
              nodes = glob.glob(f"{drm_dir}/*")
          renders = sorted((n for n in nodes if os.path.basename(n).startswith("renderD")), key=node_num)
          if renders:
              return renders[0]
          cards = sorted((n for n in nodes if os.path.basename(n).startswith("card")), key=node_num)
          return cards[0] if cards else None

      def query_renderer(node):
          egl = ctypes.CDLL("libEGL.so.1")
          gbm = ctypes.CDLL("libgbm.so.1")
          gles = ctypes.CDLL("libGLESv2.so.2")
          gbm.gbm_create_device.restype = ctypes.c_void_p
          gbm.gbm_create_device.argtypes = [ctypes.c_int]
          gbm.gbm_device_destroy.argtypes = [ctypes.c_void_p]
          egl.eglGetPlatformDisplay.restype = ctypes.c_void_p
          egl.eglGetPlatformDisplay.argtypes = [ctypes.c_uint, ctypes.c_void_p, ctypes.c_void_p]
          egl.eglInitialize.argtypes = [ctypes.c_void_p, ctypes.c_void_p, ctypes.c_void_p]
          egl.eglBindAPI.argtypes = [ctypes.c_uint]
          egl.eglCreateContext.restype = ctypes.c_void_p
          egl.eglCreateContext.argtypes = [ctypes.c_void_p, ctypes.c_void_p, ctypes.c_void_p, ctypes.POINTER(ctypes.c_int)]
          egl.eglMakeCurrent.argtypes = [ctypes.c_void_p, ctypes.c_void_p, ctypes.c_void_p, ctypes.c_void_p]
          egl.eglDestroyContext.argtypes = [ctypes.c_void_p, ctypes.c_void_p]
          egl.eglTerminate.argtypes = [ctypes.c_void_p]
          gles.glGetString.restype = ctypes.c_char_p
          gles.glGetString.argtypes = [ctypes.c_uint]

          fd = os.open(node, os.O_RDWR | os.O_CLOEXEC)
          saved = os.dup(2)
          dn = os.open(os.devnull, os.O_WRONLY)
          os.dup2(dn, 2)
          os.close(dn)
          dev = disp = ctx = None
          try:
              dev = gbm.gbm_create_device(fd)
              if not dev:
                  return None
              disp = egl.eglGetPlatformDisplay(EGL_PLATFORM_GBM_KHR, dev, None)
              if not disp or not egl.eglInitialize(disp, None, None):
                  return None
              if not egl.eglBindAPI(EGL_OPENGL_ES_API):
                  return None
              attrs = (ctypes.c_int * 3)(EGL_CONTEXT_MAJOR_VERSION, 2, EGL_NONE)
              ctx = egl.eglCreateContext(disp, None, None, attrs)
              if not ctx or not egl.eglMakeCurrent(disp, None, None, ctx):
                  return None
              raw = gles.glGetString(GL_RENDERER)
              return raw.decode(errors="replace") if raw else None
          finally:
              if disp:
                  egl.eglMakeCurrent(disp, None, None, None)
                  if ctx:
                      egl.eglDestroyContext(disp, ctx)
                  egl.eglTerminate(disp)
              if dev:
                  gbm.gbm_device_destroy(dev)
              os.close(fd)
              os.dup2(saved, 2)
              os.close(saved)

      drm_dir = sys.argv[1]
      want_print = sys.argv[2] == "--print"
      node = pick_node(drm_dir)
      if not node:
          sys.exit(2)
      try:
          renderer = query_renderer(node)
      except (OSError, AttributeError):
          sys.exit(2)
      if not renderer:
          sys.exit(2)
      if want_print:
          print(renderer)
      low = renderer.lower()
      sys.exit(0 if any(name in low for name in SOFTWARE_RENDERERS) else 1)
      PYEOF
    '';
  };

  brightnessDisplay = pkgs.writeShellApplication {
    name = "nixos-brightness-display";
    runtimeInputs = [
      pkgs.brightnessctl
      pkgs.coreutils
      pkgs.ddcutil
      pkgs.gawk
      pkgs.jq
      pkgs.util-linux
    ];
    text = ''
      # Adjust or query brightness for the focused display.
      # Uses kernel backlight for internal panels (skipping bogus devices like
      # Touch Bar backlights), DRM connector backlights when present, and
      # cached/coalesced DDC/CI via ddcutil for external monitors.
      set -uo pipefail

      backlight_path="''${NIXOS_BACKLIGHT_PATH:-/sys/class/backlight}"
      drm_path="''${NIXOS_DRM_PATH:-/sys/class/drm}"
      i2c_dev_dir="''${NIXOS_I2C_DEV_DIR:-/dev}"
      ddcutil_bin="''${NIXOS_DDCUTIL_BIN:-ddcutil}"
      cache_dir="''${NIXOS_BRIGHTNESS_CACHE_DIR:-''${XDG_RUNTIME_DIR:-/tmp}/nixos-brightness-display}"
      unavailable_ttl="''${NIXOS_DDC_UNAVAILABLE_TTL:-60}"
      range_ttl="''${NIXOS_DDC_RANGE_TTL:-10}"

      no_osd=0
      monitor=""
      pick_only=0

      while (( $# > 0 )); do
        case "$1" in
          --no-osd)
            no_osd=1
            shift
            ;;
          --monitor)
            (( $# >= 2 )) || exit 1
            monitor="$2"
            shift 2
            ;;
          --pick-backlight)
            pick_only=1
            shift
            ;;
          *)
            break
            ;;
        esac
      done

      usable_backlight() {
        local dev="$1"
        # Skip non-panel backlights such as Apple Touch Bar.
        [[ -n "$dev" && "$dev" != appletb_backlight ]] || return 1
        return 0
      }

      pick_backlight() {
        local candidate dev=""
        for candidate in "$backlight_path"/*; do
          if [[ -e "$candidate" ]] && usable_backlight "''${candidate##*/}"; then
            dev="''${candidate##*/}"
            break
          fi
        done

        # Prefer firmware/GPU panel backlights over generic fallbacks.
        for candidate in \
          "$backlight_path"/gmux_backlight \
          "$backlight_path"/amdgpu_bl* \
          "$backlight_path"/intel_backlight \
          "$backlight_path"/acpi_video*; do
          if [[ -e "$candidate" ]] && usable_backlight "''${candidate##*/}"; then
            dev="''${candidate##*/}"
            break
          fi
        done

        [[ -n "$dev" ]] || return 1
        printf '%s\n' "$dev"
      }

      if (( pick_only )); then
        pick_backlight
        exit $?
      fi

      emit_osd() {
        local pct="$1"
        (( !no_osd )) || return 0
        command -v qs >/dev/null 2>&1 || return 0
        qs ipc call osd showBrightnessPercent "$pct" >/dev/null 2>&1 \
          || qs ipc call osd showBrightness >/dev/null 2>&1 \
          || true
      }

      parse_brightnessctl_percent() {
        local line="''${1%%$'\n'*}" pct
        IFS=, read -r _ _ _ pct _ <<<"$line"
        pct="''${pct%\%}"
        [[ "$pct" =~ ^[0-9]+$ ]] || return 1
        printf '%s\n' "$pct"
      }

      backlight_brightness() {
        local out
        out="$(brightnessctl -d "$1" -m 2>/dev/null)" || return 1
        parse_brightnessctl_percent "$out"
      }

      if [[ -z "$monitor" ]] && command -v hyprctl >/dev/null 2>&1; then
        monitor="$(
          hyprctl monitors -j 2>/dev/null \
            | jq -r 'first(.[] | select(.focused == true) | .name) // ""' 2>/dev/null \
            || true
        )"
      fi

      monitor_is_internal() {
        [[ "$monitor" =~ ^(eDP|LVDS|DSI)- ]]
      }

      connector_backlight() {
        local status connector="" subsystem
        if [[ -z "$monitor" ]] || monitor_is_internal; then
          return 1
        fi

        for status in "$drm_path"/card*-"$monitor"/status; do
          [[ -e "$status" ]] || continue
          [[ -r "$status" ]] || return 1
          if [[ "$(<"$status")" == "connected" ]]; then
            [[ -z "$connector" ]] || return 1
            connector="''${status%/status}"
          fi
        done

        [[ -n "$connector" ]] || return 1

        for subsystem in "$connector"/*/subsystem; do
          [[ -L "$subsystem" ]] || continue
          if [[ "$(readlink "$subsystem")" == */class/backlight ]]; then
            subsystem="''${subsystem%/subsystem}"
            usable_backlight "''${subsystem##*/}" || continue
            printf '%s\n' "''${subsystem##*/}"
            return 0
          fi
        done
        return 1
      }

      step_backlight() {
        local device="$1" step="$2" current target set_out new_percent
        current="$(backlight_brightness "$device")" || return 1

        if [[ "$step" =~ ^\+([0-9]+)%$ ]]; then
          local amount="''${BASH_REMATCH[1]}"
          if (( amount == 5 && current < 5 )); then
            target=$(( current + 1 ))
          else
            target=$(( current + amount ))
          fi
          (( target > 100 )) && target=100
          step="''${target}%"
        elif [[ "$step" =~ ^([0-9]+)%-$ ]]; then
          local amount="''${BASH_REMATCH[1]}"
          if (( amount == 5 && current <= 5 )); then
            target=$(( current - 1 ))
          else
            target=$(( current - amount ))
          fi
          (( target < 1 )) && target=1
          step="''${target}%"
        elif [[ "$step" =~ ^([0-9]+)%$ ]]; then
          target="''${BASH_REMATCH[1]}"
          (( target < 1 )) && target=1
          (( target > 100 )) && target=100
          step="''${target}%"
        fi

        set_out="$(brightnessctl -d "$device" -m set "$step" 2>/dev/null)" || return 1
        new_percent="$(parse_brightnessctl_percent "$set_out" || backlight_brightness "$device" || true)"
        if [[ -n "$new_percent" ]]; then
          emit_osd "$new_percent"
          printf '%s\n' "$new_percent"
        fi
        return 0
      }

      cache_key="''${monitor//[^[:alnum:]_.-]/_}"
      ddc_cache="$cache_dir/$cache_key.bus"
      ddc_pending="$cache_dir/$cache_key.pending"
      ddc_state_lock="$cache_dir/$cache_key.state.lock"
      ddc_write_lock="$cache_dir/$cache_key.write.lock"

      cache_unavailable() {
        mkdir -p "$cache_dir" 2>/dev/null || true
        printf 'unavailable %s\n' "$(date +%s)" >"$ddc_cache" 2>/dev/null || true
      }

      has_i2c_devices() {
        local dev
        for dev in "$i2c_dev_dir"/i2c-*; do
          [[ -e "$dev" ]] && return 0
        done
        return 1
      }

      detect_ddc_bus() {
        "$ddcutil_bin" --skip-ddc-checks detect --brief 2>/dev/null | awk -v monitor="$monitor" '
          /I2C bus:/ {
            bus = $NF
            sub(/^.*\/i2c-/, "", bus)
          }
          /DRM connector:/ {
            connector = $NF
            sub(/^card[0-9]+-/, "", connector)
            if (connector == monitor && bus != "") {
              print bus
              exit
            }
            bus = ""
          }
        '
      }

      read_ddc_vcp() {
        local bus="$1"
        "$ddcutil_bin" --bus "$bus" --skip-ddc-checks getvcp 10 --brief 2>/dev/null | awk '
          $1 == "VCP" && toupper($2) == "10" && $3 == "C" && $4 ~ /^[0-9]+$/ && $5 ~ /^[0-9]+$/ && $5 > 0 {
            print $4, $5
            found = 1
            exit
          }
          END { exit !found }
        '
      }

      read_ddc_cache() {
        c_bus=""
        c_max=""
        c_ts=""
        c_pct=""
        if [[ -r "$ddc_cache" ]]; then
          read -r c_bus c_max c_ts c_pct <"$ddc_cache" || true
        fi
      }

      write_ddc_cache() {
        mkdir -p "$cache_dir" 2>/dev/null || true
        printf '%s %s %s %s\n' "$1" "$2" "$3" "$4" >"$ddc_cache" 2>/dev/null || true
      }

      find_ddc_bus() {
        local now=0
        read_ddc_cache
        if [[ "$c_bus" == "unavailable" ]]; then
          now="$(date +%s)"
          if [[ "$c_max" =~ ^[0-9]+$ ]] && (( now - c_max < unavailable_ttl )); then
            return 1
          fi
          c_bus=""
          rm -f "$ddc_cache"
        fi

        if ! has_i2c_devices; then
          cache_unavailable
          return 1
        fi

        if [[ ! "$c_bus" =~ ^[0-9]+$ ]]; then
          c_bus="$(detect_ddc_bus)" || true
          if [[ ! "$c_bus" =~ ^[0-9]+$ ]]; then
            cache_unavailable
            return 1
          fi
          mkdir -p "$cache_dir" 2>/dev/null || true
          printf '%s\n' "$c_bus" >"$ddc_cache" 2>/dev/null || true
        fi

        printf '%s\n' "$c_bus"
      }

      read_ddc_state() {
        local bus="" values="" cur="" max="" pct="" now=0 prev_bus="" prev_max=""
        read_ddc_cache
        prev_bus="$c_bus"
        prev_max="$c_max"

        bus="$(find_ddc_bus)" || return 1
        values="$(read_ddc_vcp "$bus")" || {
          if [[ "$prev_bus" =~ ^[0-9]+$ && "$prev_max" =~ ^[0-9]+$ ]]; then
            rm -f "$ddc_cache"
          else
            cache_unavailable
          fi
          return 1
        }
        cur="''${values%% *}"
        max="''${values##* }"
        (( max > 0 )) || return 1
        pct=$(( (cur * 100 + max / 2) / max ))
        now="$(date +%s)"
        write_ddc_cache "$bus" "$max" "$now" "$pct"
        printf '%s %s %s\n' "$bus" "$max" "$pct"
      }

      compute_target_percent() {
        local step="$1" current="$2" target=0 amount=0
        if [[ "$step" =~ ^([0-9]+)%$ ]]; then
          target="''${BASH_REMATCH[1]}"
        elif [[ "$step" =~ ^\+([0-9]+)%$ ]]; then
          amount="''${BASH_REMATCH[1]}"
          if (( amount == 5 && current < 5 )); then
            target=$(( current + 1 ))
          else
            target=$(( current + amount ))
          fi
        elif [[ "$step" =~ ^([0-9]+)%-$ ]]; then
          amount="''${BASH_REMATCH[1]}"
          if (( amount == 5 && current <= 5 )); then
            target=$(( current - 1 ))
          else
            target=$(( current - amount ))
          fi
        else
          return 1
        fi

        (( target < 1 )) && target=1
        (( target > 100 )) && target=100
        printf '%s\n' "$target"
      }

      set_ddc_coalesced() {
        local step="$1" bus="" max="" current="" target="" now=0
        local cache_fresh=0 raw_target=0

        mkdir -p "$cache_dir" 2>/dev/null || return 1

        # Compute target and coalesce pending writes under a short state lock.
        exec {state_fd}>"$ddc_state_lock"
        flock "$state_fd" || return 1

        now="$(date +%s)"
        read_ddc_cache

        if [[ "$c_bus" == "unavailable" ]]; then
          if [[ "$c_max" =~ ^[0-9]+$ ]] && (( now - c_max < unavailable_ttl )); then
            flock -u "$state_fd"
            exec {state_fd}>&-
            return 1
          fi
          rm -f "$ddc_cache"
          c_bus=""
        fi

        if [[ "$c_bus" =~ ^[0-9]+$ && "$c_max" =~ ^[0-9]+$ && "$c_ts" =~ ^[0-9]+$ && "$c_pct" =~ ^[0-9]+$ ]] \
          && (( c_max > 0 && c_ts <= now && now - c_ts < range_ttl )); then
          bus="$c_bus"
          max="$c_max"
          current="$c_pct"
          cache_fresh=1
        fi

        if [[ -r "$ddc_pending" ]]; then
          local p_pct=""
          read -r p_pct <"$ddc_pending" || true
          if [[ "$p_pct" =~ ^[0-9]+$ ]]; then
            current="$p_pct"
          fi
        fi

        if (( !cache_fresh )); then
          local state_line=""
          state_line="$(read_ddc_state)" || {
            flock -u "$state_fd"
            exec {state_fd}>&-
            return 1
          }
          read -r bus max current <<<"$state_line"
        fi

        target="$(compute_target_percent "$step" "$current")" || {
          flock -u "$state_fd"
          exec {state_fd}>&-
          return 1
        }

        write_ddc_cache "$bus" "$max" "$now" "$target"
        printf '%s\n' "$target" >"$ddc_pending"
        flock -u "$state_fd"
        exec {state_fd}>&-

        emit_osd "$target"
        printf '%s\n' "$target"

        # Serialize actual I2C writes; concurrent repeats exit immediately and
        # let the active writer drain the latest coalesced target.
        exec {write_fd}>"$ddc_write_lock"
        if ! flock -n "$write_fd"; then
          exec {write_fd}>&-
          return 0
        fi

        while true; do
          local next_pct="" next_bus="" next_max=""
          exec {state_fd}>"$ddc_state_lock"
          if ! flock "$state_fd"; then
            exec {state_fd}>&-
            break
          fi
          if [[ ! -r "$ddc_pending" ]]; then
            flock -u "$state_fd"
            exec {state_fd}>&-
            break
          fi
          read -r next_pct <"$ddc_pending" || true
          rm -f "$ddc_pending"
          read_ddc_cache
          next_bus="$c_bus"
          next_max="$c_max"
          flock -u "$state_fd"
          exec {state_fd}>&-

          [[ "$next_pct" =~ ^[0-9]+$ && "$next_bus" =~ ^[0-9]+$ && "$next_max" =~ ^[0-9]+$ ]] || break
          (( raw_target = (next_pct * next_max + 50) / 100 ))
          if ! "$ddcutil_bin" --bus "$next_bus" --skip-ddc-checks --noverify setvcp 10 "$raw_target" >/dev/null 2>&1; then
            rm -f "$ddc_cache" "$ddc_pending"
            exec {write_fd}>&-
            return 1
          fi
        done

        exec {write_fd}>&-
        return 0
      }

      use_ddc_display() {
        [[ -n "$monitor" ]] && ! monitor_is_internal
      }

      use_backlight_display() {
        [[ -z "$monitor" ]] || monitor_is_internal
      }

      # Query mode
      if (( $# == 0 )); then
        device="$(connector_backlight || true)"
        if [[ -n "$device" ]] && backlight_brightness "$device"; then
          exit 0
        fi
        if use_ddc_display; then
          line="$(read_ddc_state)" || exit 1
          read -r _ _ pct <<<"$line"
          printf '%s\n' "$pct"
          exit 0
        fi
        use_backlight_display || exit 1
        device="$(pick_backlight)" || exit 1
        backlight_brightness "$device"
        exit $?
      fi

      step="$1"

      # Connector-attached backlight (when external monitor exposes a DRM backlight)
      device="$(connector_backlight || true)"
      if [[ -n "$device" ]]; then
        mkdir -p "$cache_dir" 2>/dev/null || true
        exec {bl_lock}>"$cache_dir/backlight.lock"
        flock -n "$bl_lock" || exit 0
        step_backlight "$device" "$step"
        exit $?
      fi

      # External display via cached/coalesced DDC/CI
      if use_ddc_display; then
        set_ddc_coalesced "$step"
        exit $?
      fi

      # Internal panel (or single unknown display) via kernel backlight
      use_backlight_display || exit 1
      mkdir -p "$cache_dir" 2>/dev/null || true
      exec {bl_lock}>"$cache_dir/backlight.lock"
      flock -n "$bl_lock" || exit 0
      device="$(pick_backlight)" || exit 1
      step_backlight "$device" "$step"
    '';
  };

  kbdBacklight = pkgs.writeShellApplication {
    name = "nixos-kbd-backlight";
    runtimeInputs = [
      pkgs.brightnessctl
      pkgs.coreutils
    ];
    text = ''
      # Adjust keyboard backlight brightness using available steps.
      direction="''${1:-up}"
      device=""
      for candidate in /sys/class/leds/*kbd_backlight*; do
        if [[ -e "$candidate" ]]; then
          device="$(basename "$candidate")"
          break
        fi
      done
      [[ -n "$device" ]] || exit 0

      max_brightness="$(brightnessctl -d "$device" max 2>/dev/null || echo 0)"
      current_brightness="$(brightnessctl -d "$device" get 2>/dev/null || echo 0)"
      [[ "$max_brightness" =~ ^[0-9]+$ ]] && (( max_brightness > 0 )) || exit 0
      [[ "$current_brightness" =~ ^[0-9]+$ ]] || current_brightness=0

      step=$(( max_brightness / 10 ))
      (( step < 1 )) && step=1

      case "$direction" in
        cycle)
          new_brightness=$(( current_brightness + step ))
          (( new_brightness > max_brightness )) && new_brightness=0
          ;;
        up)
          new_brightness=$(( current_brightness + step ))
          (( new_brightness > max_brightness )) && new_brightness=$max_brightness
          ;;
        down)
          new_brightness=$(( current_brightness - step ))
          (( new_brightness < 0 )) && new_brightness=0
          ;;
        *)
          exit 0
          ;;
      esac

      brightnessctl -d "$device" set "$new_brightness" >/dev/null 2>&1 || true
    '';
  };

  touchpadToggle = pkgs.writeShellApplication {
    name = "nixos-touchpad-toggle";
    runtimeInputs = [
      pkgs.coreutils
      pkgs.jq
    ];
    text = ''
      # Enable, disable, or toggle the active Hyprland touchpad device.
      action="''${1:-toggle}"
      command -v hyprctl >/dev/null 2>&1 || exit 0

      state_file="''${XDG_RUNTIME_DIR:-/run/user/$(id -u)}/nixos-touchpad-disabled"
      device="$(
        hyprctl devices -j 2>/dev/null \
          | jq -r '[.mice[]?.name | select(test("touchpad|trackpad|syna|elan|bcm5974"; "i"))] | first // ""' \
          || true
      )"
      [[ -n "$device" ]] || exit 0
      [[ "$device" != *[[:cntrl:]]* ]] || exit 0

      quoted="''${device//\\/\\\\}"
      quoted="''${quoted//\"/\\\"}"

      apply_device() {
        hyprctl eval "hl.device({ name = \"$quoted\", enabled = $1 })" >/dev/null 2>&1 || true
      }

      case "$action" in
        on)
          rm -f "$state_file"
          apply_device true
          ;;
        off)
          apply_device false
          printf '%s\n' "$device" >"$state_file"
          ;;
        toggle)
          if [[ -f "$state_file" ]]; then
            rm -f "$state_file"
            apply_device true
          else
            apply_device false
            printf '%s\n' "$device" >"$state_file"
          fi
          ;;
      esac
    '';
  };

  powerProfileCycle = pkgs.writeShellApplication {
    name = "nixos-power-profile-cycle";
    runtimeInputs = [
      pkgs.coreutils
      pkgs.gnused
      pkgs.power-profiles-daemon
    ];
    text = ''
      # Cycle to the next available power-profiles-daemon profile.
      set -u
      profiles=()
      active_index=-1
      while IFS= read -r line; do
        [[ -n "$line" ]] || continue
        name="$(printf '%s\n' "$line" | sed -n 's/^[[:space:]]*\*\?[[:space:]]*\([a-z0-9-]\+\):[[:space:]]*$/\1/p')"
        [[ -n "$name" ]] || continue
        if [[ "$line" =~ ^[[:space:]]*\* ]]; then
          active_index=''${#profiles[@]}
        fi
        profiles+=("$name")
      done < <(powerprofilesctl list 2>/dev/null || true)

      (( ''${#profiles[@]} > 0 )) || exit 0
      if (( active_index < 0 )); then
        next_index=0
      else
        next_index=$(( (active_index + 1) % ''${#profiles[@]} ))
      fi

      powerprofilesctl set "''${profiles[$next_index]}" >/dev/null 2>&1 || exit 0
      if command -v qs >/dev/null 2>&1; then
        qs ipc call powerProfile refresh >/dev/null 2>&1 || true
      fi
    '';
  };

  audioOutputSwitch = pkgs.writeShellApplication {
    name = "nixos-audio-output-switch";
    runtimeInputs = [
      pkgs.coreutils
      pkgs.jq
      pkgs.pipewire
      pkgs.wireplumber
    ];
    text = ''
      # Cycle default PipeWire audio output sink, skipping unavailable routes.
      set -u
      next_id="$(
        pw-dump 2>/dev/null | jq -r '
          ([.[] | select(.type=="PipeWire:Interface:Metadata" and .props."metadata.name"=="default")
                | .metadata[]? | select(.key=="default.audio.sink") | .value.name] | first // "") as $cur
          | (reduce (.[] | select(.type=="PipeWire:Interface:Device")
                | { id, routes: (.info.params.EnumRoute // []) }) as $d (
              {};
              reduce ($d.routes[]? | select(.direction=="Output")) as $r (
                .;
                reduce ($r.devices[]?) as $dev (
                  .;
                  (($d.id | tostring) + ":" + ($dev | tostring)) as $k
                  | .[$k] = (
                      if .[$k] == "yes" or .[$k] == "unknown" then .[$k]
                      else ($r.available // "unknown")
                      end
                    )
                )
              )
            )) as $avail
          | [.[]
              | select(.type=="PipeWire:Interface:Node" and .info.props."media.class"=="Audio/Sink")
              | (.info.props."device.id" // null) as $dev_id
              | (.info.props."card.profile.device" // null) as $cpd
              | select(
                  $dev_id == null
                  or $cpd == null
                  or ($avail[($dev_id | tostring) + ":" + ($cpd | tostring)] // "unknown") != "no"
                )
              | { id, name: .info.props."node.name" }
            ] | sort_by(.id) as $sinks
          | if ($sinks | length) == 0 then empty else
              (($sinks | map(.name) | index($cur)) as $idx
                | if $idx != null then ($idx + 1) % ($sinks | length) else 0 end) as $next
              | $sinks[$next].id
            end
        ' || true
      )"

      [[ -n "$next_id" ]] || exit 0
      wpctl set-default "$next_id" >/dev/null 2>&1 || true
      if command -v qs >/dev/null 2>&1; then
        qs ipc call osd showVolume >/dev/null 2>&1 || true
      fi
    '';
  };

  lidEvent = pkgs.writeShellApplication {
    name = "nixos-lid-event";
    runtimeInputs = [
      pkgs.coreutils
      pkgs.gnugrep
      pkgs.hyprland
      pkgs.procps
      pkgs.systemd
    ];
    text = ''
      # Proactive lock on undocked lid close and display wake on lid open.
      # Complements logind HandleLidSwitch and smart-lid without overriding Lid Guard.
      action="''${1:-}"

      has_external_display() {
        local status connector name
        for status in /sys/class/drm/card*-*/status; do
          [[ -r "$status" ]] || continue
          connector="''${status%/status}"
          connector="''${connector##*/}"
          name="''${connector#card*-}"
          case "$name" in
            eDP-* | LVDS-* | DSI-*) continue ;;
          esac
          [[ "$(<"$status")" == "connected" ]] && return 0
        done
        return 1
      }

      lid_is_closed() {
        local f
        for f in /proc/acpi/button/lid/*/state; do
          [[ -r "$f" ]] || continue
          [[ "$(<"$f")" == *closed* ]] && return 0
        done
        return 1
      }

      case "$action" in
        close)
          if ! has_external_display && command -v qylock-lock >/dev/null 2>&1; then
            if ! pgrep -f 'qylock/lock_shell\.qml' >/dev/null 2>&1; then
              systemd-run --user --quiet --collect --unit=nixos-qylock-lock qylock-lock >/dev/null 2>&1 || true
            fi
          fi
          ;;
        open)
          if ! lid_is_closed; then
            # Guard on dpmsStatus: 0 so we never force a DRM modeset when already on.
            for _ in 1 2 3 4 5; do
              if ! hyprctl monitors 2>/dev/null | grep -q 'dpmsStatus: 0'; then
                break
              fi
              hyprctl eval "hl.dispatch(hl.dsp.dpms('on'))" >/dev/null 2>&1 || true
              sleep 0.3
            done
          fi
          ;;
      esac
    '';
  };

  nixosHyprVars = {
    isVm = hardwareProfile == "vm";
    softwareRender = hardwareProfile == "vm" && softwareRender;
    autoSoftwareFallback = hyprCfg.autoSoftwareFallback;
    softwareRenderDetectBin = "${detectSoftwareRender}/bin/nixos-detect-software-render";
    brightnessDisplayBin = "${brightnessDisplay}/bin/nixos-brightness-display";
    kbdBacklightBin = "${kbdBacklight}/bin/nixos-kbd-backlight";
    touchpadToggleBin = "${touchpadToggle}/bin/nixos-touchpad-toggle";
    powerProfileCycleBin = "${powerProfileCycle}/bin/nixos-power-profile-cycle";
    audioOutputSwitchBin = "${audioOutputSwitch}/bin/nixos-audio-output-switch";
    lidEventBin = "${lidEvent}/bin/nixos-lid-event";
    noHardwareCursors = noHardwareCursors;
    monitors = hyprCfg.monitors;
    blurEnable = hyprCfg.blur.enable;
    shadowEnable = hyprCfg.shadow.enable;
    animationsEnable = hyprCfg.animations.enable;
    touchpadEnable = hyprCfg.touchpad.enable;
    transparencyEnabled = hostCtx.theme.transparencyEnabled;
    keyboardLayout = hyprCfg.keyboardLayout;
    keyboardVariant = hyprCfg.keyboardVariant;
    terminal = defaultTerminal;
    launcherProvider = hostCtx.desktopShell.launcher.provider;
    dbusUpdateBin = "${pkgs.dbus}/bin/dbus-update-activation-environment";
    wlPasteBin = "${pkgs.wl-clipboard}/bin/wl-paste";
    cliphistBin = "${pkgs.cliphist}/bin/cliphist";
    quickshellBin = "${pkgs.quickshell}/bin/quickshell";
    desktopShellPath = config.desktop.shellEnv.NIXOS_SHELL_PATH;
    shellEnv = config.desktop.shellEnv;
    hyprColorsFile = stateLib.generatedPath config.xdg.stateHome "hyprland-colors.lua";
    visualDefaults = {
      gaps_in = hyprCfg.gapsIn;
      gaps_out = hyprCfg.gapsOut;
      border_size = hyprCfg.borderSize;
      rounding = hyprCfg.rounding;
    };
  };
in {
  services.hyprpolkitagent.enable = true;

  home.packages =
    (with pkgs; [
      wl-clipboard
      cliphist
      grim
      slurp
      satty
      hyprpicker
      playerctl
      brightnessctl
      ddcutil
    ])
    ++ [brightnessDisplay];

  wayland.windowManager.hyprland = {
    enable = true;
    package = null;
    portalPackage = null;
    configType = "lua";
    systemd = {
      enable = true;
      enableXdgAutostart = true;
      variables = ["--all"];
    };
    xwayland.enable = true;
    settings = {
      config = {
        misc = {
          disable_autoreload = true;
        };
      };
    };
    extraConfig = ''
      local hm_xdg_config_home = os.getenv("XDG_CONFIG_HOME") or ${toLua config.xdg.configHome}
      package.path = hm_xdg_config_home .. "/hypr/?.lua;" .. hm_xdg_config_home .. "/hypr/?/init.lua;" .. package.path

      require("nixos.vars")
      require("nixos.settings")
      require("nixos.monitor-workspaces")
      require("nixos.display-mode")
      require("nixos.animations")
      require("nixos.rules")
      require("nixos.keybinds")
      require("nixos.startup")
    '';
    extraLuaFiles = {
      "nixos.vars" = {
        autoLoad = false;
        content = ''
          NIXOS_HYPR = ${toLua nixosHyprVars}
        '';
      };
      "nixos.colors" = {
        autoLoad = false;
        content = ./lua/colors.lua;
      };
      "nixos.settings" = {
        autoLoad = false;
        content = ./lua/settings.lua;
      };
      "nixos.monitor-workspaces" = {
        autoLoad = false;
        content = ./lua/monitor-workspaces.lua;
      };
      "nixos.display-mode" = {
        autoLoad = false;
        content = ./lua/display-mode.lua;
      };
      "nixos.animations" = {
        autoLoad = false;
        content = ./lua/animations.lua;
      };
      "nixos.rules" = {
        autoLoad = false;
        content = ./lua/rules.lua;
      };
      "nixos.keybinds" = {
        autoLoad = false;
        content = ./lua/keybinds.lua;
      };
      "nixos.startup" = {
        autoLoad = false;
        content = ./lua/startup.lua;
      };
    };
  };

  # Neutralize Home Manager's default `hyprctl reload` onChange hook so HM
  # activation doesn't reload out-of-band; `nixos-reload-shell` runs `hyprctl reload`
  # together with refreshing NIXOS_SHELL_* env and restarting Quickshell.
  xdg.configFile."hypr/hyprland.lua".onChange = lib.mkForce "";

  # Default Satty save path in ~/Pictures/Screenshots
  xdg.configFile."satty/config.toml".text = ''
    [general]
    output-filename = "${config.home.homeDirectory}/Pictures/Screenshots/satty-%Y-%m-%d_%H-%M-%S.png"
  '';

  home.activation.ensureScreenshotsDir = lib.hm.dag.entryAfter ["writeBoundary"] ''
    run mkdir -p ${lib.escapeShellArg "${config.home.homeDirectory}/Pictures/Screenshots"}
  '';
}
