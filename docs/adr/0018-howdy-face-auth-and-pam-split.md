# Howdy IR Face Authentication and Split PAM Ordering

Amends [ADR-0011](./0011-qylock-login-and-lockscreen.md) (extending `qylock`'s `SddmShim.qml` split PAM design with a third concurrent `nixos-lock-face` context).

We enable `services.howdy` opt-in per **Host** via `nixos.security.faceAuth.{enable,devicePath,sudoPolkit.enable}` (defaulting `enable = false` in `modules/core/security.nix`, enabled on `firefly` using its stable `/dev/v4l/by-path/...` IR camera symlink). We explicitly set `services.howdy.control = "sufficient"` so face auth unlocks on its own rather than acting as nixpkgs's default `"required"` 2FA factor, disable `security.pam.howdy.enable` globally by default so the **Login Screen** (`sddm`/`sddm-greeter`), **Boot Console** (`login`), `nixos-lock-password`, and `nixos-lock-fingerprint` stay untouched, and keep `linux-enable-ir-emitter` out until hardware testing shows whether the IR emitter needs it.

## Considered Options

- **Custom parallel PAM wrapper for `sudo` and `polkit-1`**: Rejected to avoid maintaining custom root-privileged auth code. Standard Linux-PAM executes modules sequentially, so `sudo` and `polkit-1` run `howdy` → `fprintd` → `password` (via relative `rules.auth.howdy.order = fprintd.order - 10`), while the **Lockscreen** runs `nixos-lock-password`, `nixos-lock-fingerprint`, and `nixos-lock-face` genuinely in parallel inside `SddmShim.qml`.
- **Keep `fprintd` → `howdy` default order on `sudo`/`polkit-1`**: Rejected because `pam_fprintd.so` blocks waiting for a finger until timeout before Howdy ever opens the IR camera.
- **Unbounded retry loop for `nixos-lock-face`**: Rejected because continuously polling Howdy keeps the IR emitter blinking and drains battery when away; `SddmShim.qml` caps automatic face attempts at 3 with linear backoff (`2s`, `4s`).
