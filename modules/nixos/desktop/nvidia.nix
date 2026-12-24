{
  config,
  lib,
  ...
}:
let
  inherit (lib)
    mkEnableOption
    mkIf
    mkOption
    types
    ;
  cfg = config.modules.hardware.nvidia;
in
{
  options.modules.hardware.nvidia = {
    enable = mkEnableOption "NVIDIA GPU support (thin wrapper around upstream hardware.nvidia)";

    package = mkOption {
      type = types.nullOr types.package;
      default = null;
      description = ''
        Override the NVIDIA driver package. Leave null to use the upstream
        `hardware.nvidia.branch` default.
      '';
    };

    open = mkOption {
      type = types.bool;
      default = false;
      description = ''
        Use the open kernel modules. Upstream requires this to be explicit on
        driver versions >= 560; set true on Turing or newer GPUs.
      '';
    };

    modesetting = mkOption {
      type = types.bool;
      default = true;
      description = "Enable DRM modesetting (required for Wayland compositors).";
    };

    powerManagement = mkOption {
      type = types.bool;
      default = false;
      description = "Enable NVIDIA power management.";
    };

    enableContainerToolkit = mkOption {
      type = types.bool;
      default = true;
      description = "Enable nvidia-container-toolkit for CUDA in containers.";
    };

    enable32Bit = mkOption {
      type = types.bool;
      default = true;
      description = "Enable 32-bit graphics stack (needed for some apps and Steam).";
    };

    addKernelParamFbdev = mkOption {
      type = types.bool;
      default = true;
      description = "Add nvidia-drm.fbdev=1 to kernel params for Wayland.";
    };
  };

  config = mkIf cfg.enable {
    boot.kernelParams = lib.mkIf cfg.addKernelParamFbdev [
      "nvidia-drm.fbdev=1"
    ];

    # 上游 `hardware.nvidia` 模块通过这个列表判断是否启用 NVIDIA。
    services.xserver.videoDrivers = [ "nvidia" ];

    hardware = {
      graphics = {
        enable = true;
        inherit (cfg) enable32Bit;
      };

      nvidia = {
        inherit (cfg) open;
        modesetting.enable = cfg.modesetting;
        powerManagement.enable = cfg.powerManagement;
        nvidiaSettings = true;
      }
      // lib.optionalAttrs (cfg.package != null) {
        package = lib.mkDefault cfg.package;
      };

      nvidia-container-toolkit.enable = cfg.enableContainerToolkit;
    };

    environment.variables = {
      "LIBVA_DRIVER_NAME" = "nvidia";
      "__GLX_VENDOR_LIBRARY_NAME" = "nvidia";

      "NVD_BACKEND" = "direct";

      "GBM_BACKEND" = "nvidia-drm";
    };
  };
}
