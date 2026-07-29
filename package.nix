{
  stdenv,
  fetchgit,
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

stdenv.mkDerivation {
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
}
