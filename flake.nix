{
  description = "AMD XDNA NPU driver and runtime";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
  };

  outputs =
    { self, nixpkgs }:
    let
      # XDNA NPUs only ship on x86_64 Ryzen parts.
      system = "x86_64-linux";
      pkgs = import nixpkgs {
        inherit system;
        overlays = [ self.overlays.default ];
      };
    in
    {
      # `pkgs.xdna` for anyone who wants it in their own nixpkgs.
      overlays.default = final: _prev: {
        xdna = final.callPackage ./package.nix { };
      };

      packages.${system} = {
        inherit (pkgs) xdna;
        default = pkgs.xdna;
        # Sample NPU program (the same source the template ships).
        device-info = pkgs.callPackage ./templates/default/package.nix {
          inherit (pkgs) xdna;
        };
      };

      # `nix develop` here: a shell for writing NPU host code against XRT.
      devShells.${system}.default = pkgs.callPackage ./shell.nix { inherit (pkgs) xdna; };

      # `nix flake init -t github:ishrut/xdna-driver-nix` in a new project.
      templates.default = {
        path = ./templates/default;
        description = "C++ project for the AMD XDNA NPU (XRT, CMake, dev shell)";
      };

      nixosModules.default = import ./module.nix;

      checks.${system} = {
        inherit (self.packages.${system}) xdna device-info;
        devShell = self.devShells.${system}.default;
        # The installed tools must start (no NPU in the sandbox, so --help).
        tools = pkgs.runCommand "xdna-tools-smoke" { } ''
          for t in xrt-smi xclbinutil xrt-runner xrt-replay aiebu-asm aiebu-dump; do
            echo "checking $t"
            ${pkgs.xdna}/bin/$t --help > /dev/null
          done
          test -f ${pkgs.xdna}/share/xrt/amdxdna/bins/xrt_smi_phx.a
          touch $out
        '';
        # Evaluate the module in a minimal system (eval-only: forcing the
        # toplevel's drvPath runs all assertions without building a system).
        module =
          let
            nixos = nixpkgs.lib.nixosSystem {
              inherit system;
              modules = [
                self.nixosModules.default
                {
                  hardware.xilinx.xrt.npu.enable = true;
                  boot.loader.grub.enable = false;
                  fileSystems."/" = {
                    device = "none";
                    fsType = "tmpfs";
                  };
                  system.stateVersion = "26.05";
                }
              ];
            };
            inherit (nixos) config;
          in
          assert config.systemd.settings.Manager.DefaultLimitMEMLOCK == "infinity";
          assert builtins.elem config.hardware.xilinx.xrt.npu.package config.environment.systemPackages;
          pkgs.runCommand "xdna-module-eval" { } ''
            echo ${builtins.unsafeDiscardStringContext config.system.build.toplevel.drvPath} > $out
          '';
      };

      formatter.${system} = pkgs.nixfmt-tree;
    };
}
