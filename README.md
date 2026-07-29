# xdna — AMD XDNA NPU runtime for NixOS

Packages the [AMD XDNA driver](https://github.com/amd/xdna-driver) repository,
which bundles the XRT SHIM plugin and userspace tools needed to program the NPU
on Ryzen AI processors (e.g. Ryzen 8040/8050/8060, Ryzen AI 300 series, Ryzen
8600G/8700G).

Built from the `amd/xdna-driver` repo's own `xrt` submodule — no separate XRT
fetch required.

## Requirements

- **Linux kernel ≥ 6.10** with `CONFIG_DRM_ACCEL=y` and `amdxdna.ko` loaded
- **NPU firmware** at `/run/current-system/firmware/amdnpu/` (included in
  linux-firmware on most modern kernels)
- **Memory lock limit** raised to `unlimited` (see NixOS module below)

## Usage

### As a flake package

```bash
nix build github:your-username/xrt-nix
./result/bin/xrt-smi examine
```

### In your NixOS configuration

```nix
{
  imports = [ inputs.xdna.nixosModules.default ];

  hardware.xilinx.xrt.npu.enable = true;
}
```

This sets `security.pam.loginLimits` to allow the NPU to allocate locked memory,
and adds the package to `environment.systemPackages`.

### Quick test

```bash
sudo prlimit --pid=$$ --memlock=unlimited
xrt-smi examine
xrt-smi validate
```

## Files

| File | Purpose |
|------|---------|
| `flake.nix` | Flake entry point |
| `package.nix` | Builds `amd/xdna-driver` with its XRT submodule |
| `module.nix` | NixOS module (memlock limits + package) |

## How it works

The `amd/xdna-driver` repo contains the XDNA SHIM plugin
(`libxrt_driver_xdna.so`) and an `xrt` submodule. This package builds both
together, producing:

- `libxrt_driver_xdna.so` — the SHIM plugin that bridges XRT ↔ `amdxdna.ko`
- `libxrt_core.so`, `libxrt_coreutil.so` — XRT runtime libraries
- `xrt-smi`, `xclbinutil` — device management and inspection tools

## Acknowledgements

Created with [opencode](https://opencode.ai), an open-source CLI tool for
software engineering tasks.
