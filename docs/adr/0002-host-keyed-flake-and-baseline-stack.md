# Host-keyed flake layout and typed `nixos.*` baseline stack

We will key `nixosConfigurations` by **Host** (`firefly`, `vm`, and future machines) composing reusable GPU **Profiles** (`intel`, `amd`, `nvidia`, `nvidia-laptop`, `amd-nvidia-hybrid`, `vm`) via typed `nixos.*` NixOS/Home Manager options (`hosts/`, `profiles/`, `modules/nixos/`, `modules/home/`, `pkgs/`, `overlays/`, `lib/`), with Home Manager integrated (`useGlobalPkgs = true`, `useUserPackages = true`) and `checks.x86_64-linux` validating all six **Profiles**. For the system baseline, we standardize on `SilentSDDM` (with `withUWSM = false` + `sessionPackages` override), a selectable `nixos.power.backend` (`"ppd"` default on `firefly`, plus `"tlp"`, `"auto-cpufreq"`, and `"none"`), Docker Engine with `docker-compose` (replacing `podman` so there is only one container daemon), and `sops-nix` for `shadowsocks`.

## Considered Options

- **Profile-keyed `nixosConfigurations` + `variables.nix` (`example/nixos-test`)**: Rejected because keying outputs by GPU **Profile** while hardcoding `host = "firefly"` breaks multi-**Host** scaling and couples modules/aliases to untyped string imports.
- **Keep `tlp` as `firefly` default without `ppd`**: Rejected because `tlp` conflicts with `power-profiles-daemon`, which powers the v1 **Desktop Shell** Control Center switcher; gating all four backends under `nixos.power.backend` preserves manual switching.
- **Run both `docker` and `podman`, or keep `tailscale` / `sddm-astronaut` / `ly` / `greetd`**: Rejected to eliminate duplicate container daemons, unused VPN services, and redundant display manager stacks.
- **Eval-time `builtins.fromJSON` for `shadowsocks` secrets**: Rejected because reading secrets during Nix evaluation copies plaintext credentials into `/nix/store`.
