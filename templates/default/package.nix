{
  stdenv,
  cmake,
  ninja,
  xdna,
}:

stdenv.mkDerivation {
  pname = "device-info";
  version = "0.1.0";
  src = ./.;

  nativeBuildInputs = [
    cmake
    ninja
  ];
  buildInputs = [ xdna ];

  meta.mainProgram = "device-info";
}
