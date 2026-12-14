# Per-profile GPU, PRIME bus ID, NVIDIA, and VM hardware architecture

Each `profiles/<name>.nix` (`intel`, `amd`, `nvidia`, `nvidia-laptop`, `amd-nvidia-hybrid`, `vm`) will set `nixos.hardware.profile` and `lib.mkDefault` options under `nixos.hardware.{intel,amd,nvidia,vm,gpu}.*` overridable per **Host**, defaulting to a shared `hardware.graphics` (`enable32Bit = true`) baseline, explicit `null`-checked PRIME bus IDs, `open = true` + `powerManagement.enable = true` across NVIDIA **Profiles** (plus `finegrained = true` on hybrids), iGPU-first Wayland/Hyprland sessions for hybrid laptops, and QEMU/SPICE + VirtIO-GPU Hyprland quirks for `vm`.

## Considered Options

- **Keep hardcoded placeholder PRIME bus IDs (`example/nixos-test`)**: Rejected because `example/nixos-test` shipped inverted placeholder IDs (`PCI:1:0:0` / `PCI:0:2:0`) that silently misconfigure real **Hosts**; typing bus IDs as `nullOr str` with a NixOS assertion catches missing host values while letting `checks.x86_64-linux` pass synthetic IDs.
- **Set `GBM_BACKEND=nvidia-drm` and `__GLX_VENDOR_LIBRARY_NAME=nvidia` on all NVIDIA Profiles**: Rejected on `nvidia-laptop` and `amd-nvidia-hybrid` because forcing the compositor and **Desktop Shell** onto the dGPU defeats PRIME offload and prevents runtime D3 power-down.
- **Default `nvidia.open = false` on `nvidia` and `nvidia-laptop`, or install ROCm/custom `nvidia-offload` unconditionally**: Rejected to align Turing/RTX 20xx+ and RTX 50xx support under `open = true` (overridable for older Pascal GPUs), use NixOS's native `enableOffloadCmd`, and keep ROCm (`rocmPackages.clr`) opt-in via `nixos.hardware.amd.rocm.enable`.
- **Omit VirtIO-GPU Hyprland quirks or always force software rendering in `vm`**: Rejected because Hyprland 0.57's default `skip_non_kms_dmabuf_formats = true` breaks GLFW alpha `EGLConfig`s (`alacritty`/`kitty`) on `virtio-gpu`, while unconditionally setting `WLR_RENDERER_ALLOW_SOFTWARE` penalizes virgl 3D VMs.
