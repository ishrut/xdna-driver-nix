# Development shell for writing NPU host code against XRT.
#
# XRT goes in buildInputs (not packages) so the standard setup hooks wire it
# up: the cc wrapper adds its include/ and lib/, pkg-config finds xrt.pc, and
# CMake's find_package(XRT) finds share/cmake/XRT.
{
  mkShell,
  xdna,
  cmake,
  ninja,
  pkg-config,
  gdb,
  clang-tools,
}:

mkShell {
  name = "xdna-dev";

  packages = [
    cmake
    ninja
    pkg-config
    gdb
    clang-tools # clangd, clang-format
  ];

  buildInputs = [ xdna ];

  shellHook = ''
    echo "XRT $(pkg-config --modversion xrt) — XILINX_XRT=$XILINX_XRT"
    if [ "$(ulimit -l)" != unlimited ]; then
      echo "warning: memlock limit is $(ulimit -l) KiB; NPU buffers need 'unlimited'" >&2
      echo "         (enable hardware.xilinx.xrt.npu in your NixOS config)" >&2
    fi
  '';
}
