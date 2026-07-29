{
  description = "AMD XDNA NPU driver and runtime";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
  };

  outputs = { self, nixpkgs }: let
    system = "x86_64-linux";
    pkgs = import nixpkgs { inherit system; };
    xdna = pkgs.callPackage ./package.nix { };
  in {
    packages.${system} = {
      inherit xdna;
      default = xdna;
    };

    nixosModules.default = import ./module.nix;
  };
}
