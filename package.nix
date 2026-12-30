{
  lib,
  stdenv,
  fetchFromGitHub,
  cmake,
  git,
  pkg-config,
  python3,
  libuuid,
  boost,
  libdrm,
  opencl-headers,
  ocl-icd,
  libsystemtap,
  openssl,
  rapidjson,
}:

stdenv.mkDerivation {
  pname = "xdna";
  # No release tags upstream since 2.21.75 (2026-02); track main.
  version = "2.21.75-unstable-2026-12-30";

  src = fetchFromGitHub {
    owner = "amd";
    repo = "xdna-driver";
    rev = "59a9b964ee1cc5862f347a3ed77f9471852f52b5";
    hash = "sha256-uHe8ohyrBYDvotutTvQF284fO9afJZ2ml/+o+CbL6wQ=";
    # Pulls in the xrt and vtd submodules. VTD's validate archives (*.a) are
    # regular git blobs, so no LFS is required.
    fetchSubmodules = true;
  };

  strictDeps = true;

  # Literal patches use --replace-fail so upstream drift breaks the build
  # loudly instead of silently producing a different package.
  postPatch = ''
    # Build and install XRT's userspace tools (xrt-smi, xclbinutil, ...),
    # which the NPU build leaves out by default.
    sed -i -e '/src\/runtime_src\/core\/tools/d' \
           -e '/src\/runtime_src\/xrt/d' \
           -e '/EXCLUDE_FROM_ALL/ s/ EXCLUDE_FROM_ALL//' \
      CMake/xrt.cmake

    # Absolute install destinations escape $out.
    substituteInPlace CMakeLists.txt \
      --replace-fail 'set(XDNA_BIN_DIR      /bins)' 'set(XDNA_BIN_DIR .)'

    # NixOS isn't a known packaging flavour; we don't use CPack anyway.
    substituteInPlace CMake/pkg.cmake \
      --replace-fail 'message(FATAL_ERROR "Unknown Linux' 'message(STATUS "Unknown Linux'

    # Upstream builds the shim with -Werror; don't let new warnings from a
    # newer nixpkgs toolchain break the build.
    substituteInPlace src/shim/CMakeLists.txt --replace-fail '"-Werror"' ""

    pushd xrt
    substituteInPlace src/runtime_src/core/tools/xbflash2/CMakeLists.txt \
      --replace-fail '"/usr/local/bin"' '"./bin"'
    substituteInPlace src/CMake/icd.cmake \
      --replace-fail '"/etc/OpenCL/vendors"' '"./etc/OpenCL/vendors"'
    # No static glibc in nixpkgs.
    find src -type f -name "CMakeLists.txt" -exec sed -i 's/"-static"//g' {} +
    # Optional dependencies (FPGA/PCIe/OpenCL bits) shouldn't be fatal.
    find src -name "depends.cmake" -exec sed -i 's/message(FATAL_ERROR/message(STATUS/g' {} +
    # LINUX_FLAVOR is empty in the sandbox (no /etc/os-release); quote it so
    # unquoted if() comparisons don't become syntax errors.
    find src \( -name "CMakeLists.txt" -o -name "*.cmake" \) -exec \
      sed -i 's/(\''${LINUX_FLAVOR} /("''${LINUX_FLAVOR}" /g' {} +
    popd
  '';

  nativeBuildInputs = [
    cmake
    git
    pkg-config
    python3
  ];

  # XRT's public headers include <uuid/uuid.h> and <boost/format.hpp>, and its
  # CMake targets link -luuid, so consumers need these too.
  propagatedBuildInputs = [
    libuuid
    boost
  ];

  buildInputs = [
    # Hard configure-time checks in XRT's nativeLnx.cmake.
    libdrm
    opencl-headers
    ocl-icd
    libsystemtap # <sys/sdt.h> USDT probes in the shim
    openssl # libcrypto (xclbinutil)
    rapidjson # xclbinutil
  ];

  cmakeFlags = [
    "-DSKIP_KMOD=1" # in-tree amdxdna + linux-firmware are used instead
    "-DBUILD_VXDNA=OFF" # virtio guest shim, not needed on bare metal
    "-DCMAKE_BUILD_TYPE=Release"
    "-DCMAKE_INSTALL_BINDIR=bin"
    "-DCMAKE_INSTALL_INCLUDEDIR=include"
    "-DCMAKE_INSTALL_LIBDIR=lib"
  ];

  # Exports XILINX_XRT for anything that has this package as an input.
  setupHook = ./setup-hook.sh;

  postInstall = ''
    # CMake installs the VTD validate archives to share/amdxdna/bins, but the
    # shim asks XRT for "amdxdna/bins/xrt_smi_<dev>.a", which XRT resolves
    # under <prefix>/share/xrt/ and rejects (canonicalised) if it escapes
    # that directory. Move them there; the reverse symlink keeps the CMake
    # path valid and still resolves inside share/xrt.
    mkdir -p $out/share/xrt
    mv $out/share/amdxdna $out/share/xrt/amdxdna
    ln -s xrt/amdxdna $out/share/amdxdna

    # The OpenCL ICD library isn't part of the NPU build: drop the dangling
    # vendor file. (Keep setup.sh: bin/unwrapped/loader sources it before
    # exec'ing xrt-smi and friends.)
    rm -r $out/etc

    # XRT only wraps some of its tools (xrt-smi, xclbinutil). Expose the rest
    # (xrt-runner, xrt-capture, xrt-replay, ...) the same way: via the loader.
    for tool in $out/bin/unwrapped/*; do
      name=$(basename "$tool")
      [ "$name" = loader ] || [ -e "$out/bin/$name" ] && continue
      cat > "$out/bin/$name" <<EOF
    #!${stdenv.shell}
    exec "$out/bin/unwrapped/loader" -exec "$name" "\$@"
    EOF
      chmod +x "$out/bin/$name"
    done
  '';

  meta = {
    description = "AMD XDNA NPU userspace runtime (XRT + XDNA shim plugin)";
    homepage = "https://github.com/amd/xdna-driver";
    license = lib.licenses.asl20;
    platforms = [ "x86_64-linux" ];
    mainProgram = "xrt-smi";
  };
}
