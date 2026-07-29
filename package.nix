{
  stdenv,
  fetchgit,
  fetchurl,
  cmake,
  git,
  pkg-config,
  libdrm,
  libuuid,
  libsystemtap,
  curl,
  libudev-zero,
  opencl-headers,
  ocl-icd,
  boost,
  ncurses,
  openssl,
  rapidjson,
  protobuf,
  python3,
}:

let
  # VTD validation archives (xrt-smi validate uses these)
  vtd-npu3 = fetchurl {
    url = "https://github.com/Xilinx/VTD/raw/c79b5d21568a4ffa5b0612a8279b352fc4e1109a/archive/npu3/xrt_smi_npu3.a";
    sha256 = "12x2zlwmzcb50sxsz71y1gwhdsvvdkiq8b9ig0awg15iks5y4wjw";
  };
  vtd-phx = fetchurl {
    url = "https://github.com/Xilinx/VTD/raw/c79b5d21568a4ffa5b0612a8279b352fc4e1109a/archive/phx/xrt_smi_phx.a";
    sha256 = "0265jpqqy4f9sb6q2wd1nn3ldfbiab2jlk3hphyz7p77iq1z4w09";
  };
  vtd-strx = fetchurl {
    url = "https://github.com/Xilinx/VTD/raw/c79b5d21568a4ffa5b0612a8279b352fc4e1109a/archive/strx/xrt_smi_strx.a";
    sha256 = "0b7k7v675japfchg78ih3jbcs9i8ajvxj3jl015n1z7kbh6lyf2p";
  };
in stdenv.mkDerivation {
  pname = "xdna";
  version = "2026.2";

  src = fetchgit {
    url = "https://github.com/amd/xdna-driver";
    rev = "2.21.75";
    hash = "sha256-bBiI42bwap6O59MQdIylX7uz+fLUF75RTyNWTJfAFds=";
    fetchSubmodules = true;
  };

  postPatch = ''
    # Include XRT tools excluded by default in NPU builds
    sed -i '/src\/runtime_src\/core\/tools/d' CMake/xrt.cmake
    sed -i '/src\/runtime_src\/xrt/d' CMake/xrt.cmake
    sed -i '/EXCLUDE_FROM_ALL/ s/ EXCLUDE_FROM_ALL//' CMake/xrt.cmake

    # Fix /bins test install dir to relative
    sed -i 's|set(XDNA_BIN_DIR[[:space:]]*/bins)|set(XDNA_BIN_DIR .)|' CMakeLists.txt

    # Don't fatal-error on unknown distro (NixOS)
    sed -i 's|message(FATAL_ERROR "Unknown Linux|message(STATUS "Unknown Linux|' \
      CMake/pkg.cmake

    # Patch XRT submodule
    pushd xrt
    find src -type f -name "CMakeLists.txt" -exec sed -i 's/"-static"//g' {} +
    find src -name "depends.cmake" -exec sed -i 's/message(FATAL_ERROR/message(STATUS/g' {} +
    sed -i 's|"/usr/local/bin"|"./bin"|g' \
      src/runtime_src/core/tools/xbflash2/CMakeLists.txt
    sed -i 's|"/etc/OpenCL/vendors"|"./etc/OpenCL/vendors"|g' \
      src/CMake/icd.cmake
    popd
  '';

  nativeBuildInputs = [
    cmake
    git
    pkg-config
    python3
  ];

  buildInputs = [
    libdrm
    libuuid
    libsystemtap
    curl
    libudev-zero
    opencl-headers
    ocl-icd
    boost
    ncurses
    openssl
    rapidjson
    protobuf
  ];

  cmakeFlags = [
    "-DSKIP_KMOD=1"
    "-DBUILD_VXDNA=OFF"
    "-DCMAKE_BUILD_TYPE=Release"
    "-DCMAKE_INSTALL_BINDIR=bin"
    "-DCMAKE_INSTALL_INCLUDEDIR=include"
    "-DCMAKE_INSTALL_LIBDIR=lib"
  ];

  postInstall = ''
    # Install VTD validation archives for xrt-smi validate.
    # The platform_path() function in libxrt_coreutil resolves relative
    # archive names via <XRT_INSTALL_PREFIX>/share/xrt/, so place them there.
    # (For VE2 the path is resolved differently, but BUILD_VXDNA=OFF.)
    mkdir -p $out/share/xrt/amdxdna/bins
    cp ${vtd-phx}  $out/share/xrt/amdxdna/bins/xrt_smi_phx.a
    cp ${vtd-npu3} $out/share/xrt/amdxdna/bins/xrt_smi_npu3.a
    cp ${vtd-strx} $out/share/xrt/amdxdna/bins/xrt_smi_strx.a

    # Also install at the path CMake would have used (for consistency)
    mkdir -p $out/share/amdxdna/bins
    cp ${vtd-phx}  $out/share/amdxdna/bins/xrt_smi_phx.a
    cp ${vtd-npu3} $out/share/amdxdna/bins/xrt_smi_npu3.a
    cp ${vtd-strx} $out/share/amdxdna/bins/xrt_smi_strx.a
  '';
}
