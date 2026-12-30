# xdna — AMD XDNA NPU runtime for NixOS

Packages the [AMD XDNA driver](https://github.com/amd/xdna-driver) repository,
which bundles the XRT SHIM plugin and userspace tools needed to program the NPU
on Ryzen AI processors (e.g. Ryzen 8040/8050/8060, Ryzen AI 300 series, Ryzen
8600G/8700G).

Built from the `amd/xdna-driver` repo's own `xrt` and `vtd` submodules — no
separate XRT or validation-archive fetch required. Tracks upstream `main`
(currently `59a9b96`, XRT 2.28.0), since AMD has not tagged a release since
2.21.75 (Feb 2026).

Tested on a Ryzen 5 8600G (Phoenix NPU, `RyzenAI-npu1`) with the in-tree
driver: `xrt-smi examine` and `xrt-smi validate` pass.

## Requirements

- **Linux kernel ≥ 6.14** (in-tree `amdxdna`, `CONFIG_DRM_ACCEL_AMDXDNA`)
- **NPU firmware** at `/run/current-system/firmware/amdnpu/` (included in
  linux-firmware on most modern kernels)
- **Memory lock limit** raised to `unlimited` (see NixOS module below)

There is no binary cache: the first build compiles XRT from source, which
takes a while.

## Usage

### As a flake package

```bash
nix build github:ishrut/xdna-driver-nix
./result/bin/xrt-smi examine
```

### In your NixOS configuration

```nix
# flake.nix
inputs.xdna.url = "github:ishrut/xdna-driver-nix";

# configuration.nix
{
  imports = [ inputs.xdna.nixosModules.default ];

  hardware.xilinx.xrt.npu.enable = true;
}
```

| Option | Default | Description |
|--------|---------|-------------|
| `hardware.xilinx.xrt.npu.enable` | `false` | Enable NPU support |
| `hardware.xilinx.xrt.npu.package` | built from `package.nix` against your system's nixpkgs | Package to install |
| `hardware.xilinx.xrt.npu.raiseMemlockLimit` | `true` | Lift the memlock limit (see below) |

Enabling it:

- adds the package to `environment.systemPackages` (`xrt-smi`, libraries)
- lifts the memlock limit for login sessions (`security.pam.loginLimits`) and
  all systemd units, including `systemd --user`
  (`systemd.settings.Manager.DefaultLimitMEMLOCK`), as upstream requires for
  NPU buffer allocation; turn this off with `raiseMemlockLimit = false`
- installs upstream's udev rule making `/dev/accel/accel*` user-accessible
- enables redistributable firmware (for `amdnpu/*`) by default
- asserts the kernel is new enough to have the in-tree driver

The module is what you want for *running* things. It does not make the XRT
headers visible to compilers system-wide; that is what a dev shell is for.

### Quick test

```bash
xrt-smi examine
xrt-smi validate
```

## Writing code for the NPU

The package ships XRT's headers (`include/xrt/…`, `hip/`, `aiebu/`),
`xrt.pc` for pkg-config and `share/cmake/XRT` for CMake. Put it in a shell's
**`buildInputs`** and Nix's setup hooks do the rest: the compiler gets the
include and library paths, `pkg-config xrt` works, `find_package(XRT)` works,
and `XILINX_XRT` is exported for XRT-based tools that look for it.

This covers host-side code: opening the device, allocating buffers, and
running pre-built kernels/ELFs. Toolchains for compiling NPU kernels are
separate projects and not packaged here.

### New project from the template

```bash
mkdir my-npu-app && cd my-npu-app
nix flake init -t github:ishrut/xdna-driver-nix
git init && git add .
nix develop
cmake -B build -G Ninja && cmake --build build
./build/device-info
```

The template is a CMake C++ project with a dev shell and a `packages.default`
that builds it; `src/main.cpp` lists the NPUs XRT can see.

### Adding XRT to an existing dev shell

```nix
{
  inputs = {
    nixpkgs.follows = "xdna/nixpkgs"; # optional: share nixpkgs with xdna
    xdna.url = "github:ishrut/xdna-driver-nix";
  };

  outputs = { nixpkgs, xdna, ... }: let
    system = "x86_64-linux";
    pkgs = nixpkgs.legacyPackages.${system};
  in {
    devShells.${system}.default = pkgs.mkShell {
      packages = [ pkgs.cmake pkgs.pkg-config ];
      buildInputs = [ xdna.packages.${system}.xdna ]; # not `packages`
    };
  };
}
```

Then in CMake:

```cmake
find_package(XRT REQUIRED)
target_link_libraries(app PRIVATE XRT::xrt_coreutil)
```

or by hand: `c++ app.cpp $(pkg-config --cflags --libs xrt)`.

There is also an overlay (`overlays.default`, which adds `pkgs.xdna`) and a ready
shell for this repo: `nix develop github:ishrut/xdna-driver-nix`.

## Flake outputs

| Output | What |
|--------|------|
| `packages.x86_64-linux.{default,xdna}` | XRT + XDNA shim + tools + headers |
| `packages.x86_64-linux.device-info` | The template's sample program, built |
| `devShells.x86_64-linux.default` | cmake, ninja, pkg-config, gdb, clangd + XRT |
| `templates.default` | Starter NPU C++ project |
| `overlays.default` | Adds `pkgs.xdna` |
| `nixosModules.default` | `hardware.xilinx.xrt.npu` |
| `checks.x86_64-linux.*` | Package, sample program, tool smoke test, dev shell, module evaluation |
| `formatter.x86_64-linux` | `nix fmt` (nixfmt-tree) |

## Files

| File | Purpose |
|------|---------|
| `flake.nix` | Flake entry point |
| `package.nix` | Builds `amd/xdna-driver` with its `xrt` and `vtd` submodules |
| `setup-hook.sh` | Exports `XILINX_XRT` for anything that depends on the package |
| `shell.nix` | Dev shell |
| `module.nix` | NixOS module |
| `templates/default/` | Project template (also built as `device-info`) |

## How it works

The `amd/xdna-driver` repo contains the XDNA SHIM plugin
(`libxrt_driver_xdna.so`) and an `xrt` submodule. This package builds both
together, producing:

- `libxrt_driver_xdna.so` — the SHIM plugin that bridges XRT ↔ `amdxdna.ko`
- `libxrt_core.so`, `libxrt_coreutil.so` — XRT runtime libraries
- `xrt-smi`, `xclbinutil` — device management and inspection tools
- `xrt-runner`, `xrt-capture`, `xrt-replay` — run recipes, capture and replay
  XRT application runs
- `aiebu-asm`, `aiebu-dump`, `aiebu-transform` — AIE control-code tools
- headers, `xrt.pc` and `share/cmake/{XRT,AIEBU}` for building against XRT
- VTD validate archives (`share/xrt/amdxdna/bins/xrt_smi_{phx,strx,npu3}.a`)
  used by `xrt-smi validate`

Packaging notes:

- XRT's tools are real binaries in `bin/unwrapped/`; the commands in `bin/`
  start them through XRT's `loader`, which sources `setup.sh`. XRT only
  ships wrappers for some tools, so the package adds the missing ones.
- The validate archives live under `share/xrt/` because that is where XRT
  looks, and it refuses paths that resolve outside that directory;
  `share/amdxdna` is a symlink into it.
- XRT's public headers need libuuid and Boost, so those are propagated to
  anything that builds against the package.

Not included, on purpose: the out-of-tree `amdxdna.ko` and its firmware
(`SKIP_KMOD=1`; the in-tree driver and linux-firmware are used), the virtio
guest shim (`BUILD_VXDNA=OFF`), and shim tests.

## Updating to a newer upstream commit

1. In `package.nix`, set `rev` to the new commit, update `version`
   (`2.21.75-unstable-YYYY-MM-DD`) and set `hash = lib.fakeHash;`.
2. `nix build .#xdna.src` and copy the `got:` hash into `package.nix`.
3. `nix flake check -L`. The patches use `--replace-fail`, so if upstream
   changed what they target the build stops and says which one.
4. On the NPU: `nix build .#xdna && ./result/bin/xrt-smi validate`.

## Acknowledgements

- [AMD](https://github.com/amd/xdna-driver) and
  [Xilinx](https://github.com/Xilinx/XRT) for the XDNA driver, XRT and the VTD
  validation archives this flake packages.
- Initially created with [opencode](https://opencode.ai); updated to track
  upstream `main` and extended (dev shell, template, overlay, checks) with
  [Claude Code](https://claude.com/claude-code).
