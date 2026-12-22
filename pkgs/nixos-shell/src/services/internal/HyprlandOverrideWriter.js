.pragma library

function luaSnippet(rounding, blurEnabled, shadowEnabled, animationsEnabled) {
  return "hl.config({"
    + "decoration={rounding=" + rounding
    + ",blur={enabled=" + (blurEnabled ? "true" : "false") + "}"
    + ",shadow={enabled=" + (shadowEnabled ? "true" : "false") + "}},"
    + "animations={enabled=" + (animationsEnabled ? "true" : "false") + "}"
    + "})"
}

function overrideFileContent(rounding, blurEnabled, shadowEnabled, animationsEnabled) {
  return "return {\n"
    + "  rounding = " + rounding + ",\n"
    + "  blur_enabled = " + (blurEnabled ? "true" : "false") + ",\n"
    + "  shadow_enabled = " + (shadowEnabled ? "true" : "false") + ",\n"
    + "  animations_enabled = " + (animationsEnabled ? "true" : "false") + ",\n"
    + "}\n"
}

function hyprEvalCommand(hyprlandAvailable, rounding, blurEnabled, shadowEnabled, animationsEnabled) {
  if (!hyprlandAvailable) return ""
  const expr = luaSnippet(rounding, blurEnabled, shadowEnabled, animationsEnabled)
  return "hyprctl eval " + JSON.stringify(expr) + " >/dev/null 2>&1 || true"
}
