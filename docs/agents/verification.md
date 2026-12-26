# Verification & Testing Guide

## Nix Checks (`checks/default.nix`)

Run checks with `nix build --no-link -L .#checks.x86_64-linux.<name>`:

- **Eval checks:** `eval-hotspot`, `eval-zbook`, `eval-vm` (plus other targets under `checks/eval/`).
- **Hotspot contract tests:** `hotspot-contract` (stubbed Python daemon/CLI suite in `checks/hotspot/test_contract.py`).
- **Desktop Shell checks:** `quickshell-js-tests`, `quickshell-lint`, `quickshell-ipc`.
- **Static & format checks:** `formatting` (Alejandra), `python-lint` (Ruff `E,F,W`), `shell-lint` (ShellCheck `-S warning`).

## Fast Local Iteration Loops

Run fast checks before building the Nix sandbox derivation:

```bash
# Python contract tests (much faster than rebuilding the Nix derivation)
HOTSPOT_SRC="$PWD/pkgs/nixos-hotspot" PYTHONDONTWRITEBYTECODE=1 \
  python3 -m unittest discover -s checks/hotspot -p 'test_*.py' -v

# Pure QML JS helpers
node checks/js/test-hotspot.js
```

## Repo Testing Gotchas

- **`node:vm` cross-realm equality:** `checks/js/` tests execute `.pragma library` files inside `vm.runInContext(...)`, so returned arrays/objects have a different realm prototype than `node:assert`'s `deepEqual`. Compare via `JSON.parse(JSON.stringify(...))` or individual field assertions.
- **`zbook` `sudo` PAM order:** On `zbook`, `sudo` invokes Howdy/fprintd before `pam_unix` stdin password auth. Non-interactive `sudo -S` can block on the fingerprint reader; prefer unprivileged socket/CLI paths where available, or hand the user a single self-cleaning script to run interactively once.
