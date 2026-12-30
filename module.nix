{
  config,
  lib,
  pkgs,
  ...
}:

let
  cfg = config.hardware.xilinx.xrt.npu;
in
{
  options.hardware.xilinx.xrt.npu = {
    enable = lib.mkEnableOption "AMD XDNA NPU support (XRT runtime, xrt-smi)";

    package = lib.mkOption {
      description = "The XRT + XDNA shim package to install.";
      type = lib.types.package;
      # Built against the system's nixpkgs, so it shares its glibc/boost.
      default = pkgs.callPackage ./package.nix { };
      defaultText = lib.literalExpression "pkgs.callPackage ./package.nix { }";
    };

    raiseMemlockLimit = lib.mkOption {
      description = ''
        Lift the locked-memory limit to unlimited, as upstream requires for
        NPU buffer allocation. Applies to PAM login sessions and to every
        systemd unit (which includes `user@.service`, i.e. `systemd --user`).
      '';
      type = lib.types.bool;
      default = true;
    };
  };

  config = lib.mkIf cfg.enable (
    lib.mkMerge [
      {
        assertions = [
          {
            # amdxdna was merged into mainline in 6.14 (DRM_ACCEL_AMDXDNA).
            assertion = lib.versionAtLeast config.boot.kernelPackages.kernel.version "6.14";
            message = "hardware.xilinx.xrt.npu requires a kernel >= 6.14 (in-tree amdxdna driver).";
          }
        ];

        environment.systemPackages = [ cfg.package ];

        # NPU firmware (amdnpu/*) ships in linux-firmware.
        hardware.enableRedistributableFirmware = lib.mkDefault true;

        # Same rule upstream's postinst installs: let users open the NPU.
        services.udev.extraRules = ''
          KERNEL=="accel*", DRIVERS=="amdxdna", MODE="0666"
        '';
      }

      (lib.mkIf cfg.raiseMemlockLimit {
        security.pam.loginLimits = [
          {
            domain = "*";
            type = "soft";
            item = "memlock";
            value = "unlimited";
          }
          {
            domain = "*";
            type = "hard";
            item = "memlock";
            value = "unlimited";
          }
        ];
        systemd.settings.Manager.DefaultLimitMEMLOCK = "infinity";
      })
    ]
  );
}
