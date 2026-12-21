.pragma library

var COLOR_KEYS = [
  "sourceColor",
  "surface",
  "surfaceTint",
  "surfaceDim",
  "surfaceBright",
  "surfaceContainerLowest",
  "surfaceContainerLow",
  "surfaceContainer",
  "surfaceContainerHigh",
  "surfaceContainerHighest",
  "fgSurface",
  "fgSurfaceVariant",
  "primary",
  "fgPrimary",
  "primaryContainer",
  "fgPrimaryContainer",
  "primaryFixed",
  "primaryFixedDim",
  "fgPrimaryFixed",
  "fgPrimaryFixedVariant",
  "secondary",
  "fgSecondary",
  "secondaryContainer",
  "fgSecondaryContainer",
  "secondaryFixed",
  "secondaryFixedDim",
  "fgSecondaryFixed",
  "fgSecondaryFixedVariant",
  "tertiary",
  "fgTertiary",
  "tertiaryContainer",
  "fgTertiaryContainer",
  "tertiaryFixed",
  "tertiaryFixedDim",
  "fgTertiaryFixed",
  "fgTertiaryFixedVariant",
  "outline",
  "outlineVariant",
  "error",
  "fgError",
  "errorContainer",
  "fgErrorContainer",
  "success",
  "fgSuccess",
  "successContainer",
  "fgSuccessContainer",
  "inverseSurface",
  "inverseFgSurface",
  "inversePrimary",
  "scrim",
  "shadow",
  "altSurface",
  "altPrimary",
  "altSecondary",
  "altTertiary",
  "altFgSurface"
];

function pickColor(colors, key, fallback) {
  if (!colors) return fallback;
  var value = colors[key];
  return typeof value === "string" && value.length > 0 ? value : fallback;
}

function buildPalette(data, currentTarget, modeFallback, schemeFallback, wallpaperFallback) {
  var c = data.colors;
  var palette = {
    mode: (data.mode === "light" || data.mode === "dark") ? data.mode : modeFallback,
    scheme: schemeFallback,
    wallpaper: data.wallpaper ? String(data.wallpaper) : wallpaperFallback
  };
  for (var i = 0; i < COLOR_KEYS.length; i++) {
    var key = COLOR_KEYS[i];
    palette[key] = pickColor(c, key, currentTarget[key]);
  }
  return palette;
}

function applyPalette(target, palette) {
  target.mode = palette.mode;
  target.scheme = palette.scheme;
  for (var i = 0; i < COLOR_KEYS.length; i++) {
    var key = COLOR_KEYS[i];
    target[key] = palette[key];
  }
}
