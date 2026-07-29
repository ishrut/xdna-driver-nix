{ config, lib, pkgs, ... }:

let
  cfg = config.hardware.xilinx.xrt.npu;
in {
  options.hardware.xilinx.xrt.npu = {
    enable = lib.mkEnableOption "AMD XDNA NPU support";
    package = lib.mkOption {
      description = "XRT package to use for NPU support";
      type = lib.types.package;
      default = pkgs.callPackage ./package.nix { };
    };
  };

  config = lib.mkIf cfg.enable {
    environment.systemPackages = [ cfg.package ];
    security.pam.loginLimits = [
      { domain = "*"; type = "soft"; item = "memlock"; value = "unlimited"; }
      { domain = "*"; type = "hard"; item = "memlock"; value = "unlimited"; }
    ];
  };
}
