{
  description = "AMD XDNA NPU application";

  inputs = {
    xdna.url = "github:ishrut/xdna-driver-nix";
    # Share the XRT build's nixpkgs so nothing is built twice.
    nixpkgs.follows = "xdna/nixpkgs";
  };

  outputs =
    { nixpkgs, xdna, ... }:
    let
      system = "x86_64-linux";
      pkgs = nixpkgs.legacyPackages.${system};
      xrt = xdna.packages.${system}.xdna;
    in
    {
      packages.${system}.default = pkgs.callPackage ./package.nix { xdna = xrt; };

      devShells.${system}.default = pkgs.mkShell {
        packages = with pkgs; [
          cmake
          ninja
          pkg-config
          gdb
          clang-tools
        ];
        # buildInputs, so include paths, pkg-config and find_package(XRT) work.
        buildInputs = [ xrt ];
      };
    };
}
