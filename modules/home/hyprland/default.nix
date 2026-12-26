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

      drm_dir="''${NIXOS_DRM_DEV_DIR:-/dev/dri}"
      if [[ "''${WLR_RENDERER_ALLOW_SOFTWARE:-}" == "1" ]] && ! compgen -G "$drm_dir/*" >/dev/null; then
        [[ "''${1:-}" == "--print" ]] && printf 'llvmpipe (env)\n'
        exit 0
      fi
      if ! compgen -G "$drm_dir/*" >/dev/null; then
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
          if ! lid_is_closed && command -v hyprctl >/dev/null 2>&1; then
            hyprctl eval "hl.dispatch(hl.dsp.dpms('on'))" >/dev/null 2>&1 || true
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

  home.packages = with pkgs; [
    wl-clipboard
    cliphist
    grim
    slurp
    satty
    hyprpicker
    playerctl
    brightnessctl
  ];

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

  # Neutralize Home Manager's default `hyprctl reload` onChange hook:
  # reloading a Lua config re-executes the script and desyncs __lua keybind dispatch.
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
