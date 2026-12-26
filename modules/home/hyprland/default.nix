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

  nixosHyprVars = {
    isVm = hardwareProfile == "vm";
    softwareRender = hardwareProfile == "vm" && softwareRender;
    autoSoftwareFallback = hyprCfg.autoSoftwareFallback;
    softwareRenderDetectBin = "${detectSoftwareRender}/bin/nixos-detect-software-render";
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
