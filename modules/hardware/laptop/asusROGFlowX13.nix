{
  config,
  options,
  lib,
  pkgs,
  ...
}@inputs:
{
  options.modules.hardware.laptop.asus-rog-flow-x13 = {
    enable = lib.options.mkEnableOption {
      type = lib.types.bool;
      default = false;
      description = "Enable support for the Asus ROG Flow X13";
    };
  };

  config = lib.modules.mkIf config.modules.hardware.laptop.asus-rog-flow-x13.enable {
    nixpkgs.config.allowUnfree = true;
    nixpkgs.config.cudaSupport = true;
    # Secure boot
    boot.loader.systemd-boot.enable = lib.mkForce false;
    boot.loader.systemd-boot.configurationLimit = 5;
    boot.lanzaboote = {
      enable = true;
      pkiBundle = "/etc/secureboot";
    };
    boot.loader.efi.canTouchEfiVariables = true;
    services = {
      # Enable different input methods
      libinput = {
        enable = true;
        touchpad.tapping = true;
        touchpad.naturalScrolling = true;
      };
      xserver = {
        wacom.enable = true;
      };
    };
    # power management
    powerManagement.powertop.enable = true;
    # Hibernate when on battery and charge drops to 5% (UPower only acts
    # while discharging, so this never fires when plugged in).
    services.upower = {
      enable = true;
      usePercentageForPolicy = true;
      percentageLow = 15;
      percentageCritical = 8;
      percentageAction = 5;
      criticalPowerAction = "Hibernate";
    };
    # `nixos-generate-config --show-hardware-config` doesn't detect mount options automatically,
    # so to enable compression, you must specify it and other mount options
    # in a persistent configuration
    # https://nixos.wiki/wiki/Btrfs
    fileSystems = {
      "/".options = [ "compress=zstd" ];
      "/home".options = [ "compress=zstd" ];
      "/nix".options = [
        "compress=zstd"
        "noatime"
      ];
    };
    hardware = {
      sensor.iio.enable = true;
      enableRedistributableFirmware = true;
    };
    # AMD settings
    boot.initrd.kernelModules = [
      "kvm-amd"
      "amdgpu"
    ];
    programs.corectrl.enable = true;
    services.thermald.enable = true;
    # NVIDIA settings
    hardware = {
      nvidia = {
        package = config.boot.kernelPackages.nvidiaPackages.stable;
        open = true; # needed for kernelSuspendNotifier (suspend-then-hibernate)
        modesetting.enable = true;
        powerManagement.enable = true;
        powerManagement.finegrained = true;
        nvidiaSettings = true;
        prime = {
          offload.enable = true;
          offload.enableOffloadCmd = true;
          amdgpuBusId = "PCI:08:00:0";
          nvidiaBusId = "PCI:01:00:0";
        };
      };
      graphics = {
        enable = true;
        # driSupport = true;
        enable32Bit = true;
        extraPackages = with pkgs.stable; [
          rocmPackages.clr.icd
        ];
      };
    };
    services.xserver.videoDrivers = [
      "nvidia"
      "amdgpu"
    ];

    environment.systemPackages = with pkgs; [
      # OpenCL
      clinfo
      # Secure boot
      sbctl
      # NVIDIA
      vulkan-tools
      vulkan-loader
      vulkan-headers
      radeontop
      powertop
      config.boot.kernelPackages.turbostat
      config.boot.kernelPackages.cpupower
      cudatoolkit
      ryzenadj
      # pkgs.cudaPackages.cuda-samples
      pciutils
      (writeShellScriptBin "powerprofilesctl-cycle" ''
        case $(${pkgs.power-profiles-daemon}/bin/powerprofilesctl get) in
          power-saver)
            ${pkgs.libnotify}/bin/notify-send -a \"changepowerprofile\" -u low -i /etc/nixos/xmonad/icon/powerprofilesctl-balanced.png \"powerprofile: balanced\"
            ${pkgs.power-profiles-daemon}/bin/powerprofilesctl set balanced;;
          balanced)
            ${pkgs.libnotify}/bin/notify-send -a \"changepowerprofile\" -u low -i /etc/nixos/xmonad/icon/powerprofilesctl-performance.png \"powerprofile: performance\"
            ${pkgs.power-profiles-daemon}/bin/powerprofilesctl set performance;;
          performance)
            ${pkgs.libnotify}/bin/notify-send -a \"changepowerprofile\" -u low -i /etc/nixos/xmonad/icon/powerprofilesctl-power-saver.png \"powerprofile: power-saver\"
            ${pkgs.power-profiles-daemon}/bin/powerprofilesctl set power-saver;;
        esac
      '')
      (writeShellScriptBin "asusrog-dgpu-disable" ''
        echo 1 | sudo tee /sys/devices/platform/asus-nb-wmi/dgpu_disable
        echo 1 | sudo tee /sys/bus/pci/rescan
        echo 1 | sudo tee /sys/devices/platform/asus-nb-wmi/dgpu_disable
        echo "please logout and login again to use integrated graphics"
      '')
      (writeShellScriptBin "asusrog-dgpu-enable" ''
        echo 0 |sudo tee /sys/devices/platform/asus-nb-wmi/dgpu_disable
        echo 1 |sudo tee /sys/bus/pci/rescan
        echo 0 |sudo tee /sys/devices/platform/asus-nb-wmi/dgpu_disable
        echo "please reboot to use discrete graphics"
      '')
    ];
    programs.rog-control-center.enable = true;
    # Start the fingerprint driver at boot
    systemd.services.fprintd = {
      wantedBy = [ "multi-user.target" ];
      serviceConfig.Type = "simple";
    };
    services.fprintd = {
      enable = true;
      package = (
        (pkgs.fprintd.override {
          libfprint = pkgs.libfprint.overrideAttrs (oldAttrs: {
            src = pkgs.fetchFromGitHub {
              owner = "quoteme";
              repo = "libfprint";
              rev = "8bc24a48cc33cf4b02120628a6a156d05a9f8847";
              hash = "sha256-u9E/rMrgtnUcC8P5b/rOtGi164x1IOYdrKkmnXpHlUA=";
            };
            patches = [ ];
          });
        })
      );
    };
    services.asusd = {
      enable = true;
      # enableUserService = true;
      # fanCurvesConfig = builtins.readFile ../config/fan_curves.ron;
    };
    services.power-profiles-daemon.enable = true;
    services.acpid.enable = true;
    services.udev.extraHwdb = ''
      evdev:input:b0003v0B05p19B6*
        KEYBOARD_KEY_ff31007c=f20 # x11 mic-mute
    '';
    # We use the following UDEV rule, to allow normal users to change the keyboard backlight by writing its value (0,1,2,3) into:
    # /devices/pci0000:00/0000:00:08.1/0000:08:00.3/usb1/1-3/1-3:1.0/0003:0B05:19B6.0001/leds/asus::kbd_backlight/brightness
    services.udev.extraRules = ''
      ACTION=="add", SUBSYSTEM=="leds", KERNEL=="asus::kbd_backlight", MODE="0666", RUN+="${pkgs.coreutils}/bin/chmod a+w /sys%p/brightness"
    '';
    # Keyboard backlight is dead after resuming from hibernation.
    # After S4 the N-KEY USB device lost power, so the kernel calls hid-asus'
    # reset_resume(), which (as of 7.2) only restarts the touchpad and never
    # re-sends the "ASUS Tech.Inc." handshake that asus_probe() does. Without it
    # the MCU ignores backlight reports. Rebinding hid-asus re-runs probe:
    # handshake + listener re-registration, which makes asus-wmi push the
    # current brightness again.
    systemd.services.asus-kbd-backlight-hibernate-fix =
      let
        targets = [
          "hibernate.target"
          "hybrid-sleep.target"
          "suspend-then-hibernate.target"
          "suspend.target"
        ];
      in
      {
        description = "Re-initialise ASUS N-KEY keyboard (backlight) after hibernation";
        after = targets;
        wantedBy = targets;
        serviceConfig.Type = "oneshot";
        script = ''
          drv=/sys/bus/hid/drivers/asus
          for dev in "$drv"/0003:0B05:19B6.*; do
            [ -e "$dev" ] || continue
            id=$(basename "$dev")
            echo "rebinding $id"
            echo "$id" > "$drv/unbind"
            echo "$id" > "$drv/bind"
          done
        '';
      };

    # tablet-mode patch
    # See: https://github.com/camillemndn/nixos-config/blob/f71c2b099bec17ceb8a894f099791447deac70bf/hardware/asus/gv301qe/default.nix#L46
    hardware.deviceTree.enable = false;
    # boot.kernelPatches = [
    #   {
    #     name = "asus-rog-flow-x13-tablet-mode";
    #     patch = builtins.fetchurl {
    #       url = "https://gitlab.com/asus-linux/fedora-kernel/-/raw/rog-6.13/PATCH-0-1-HID-amd_sfh-Add-support-for-tablet-mode.patch?ref_type=heads";
    #       sha256 = "sha256:0dmncwvkl24qqzfm4mnccjp3sin6fd1y8jbilb92mva75dd4mj9m";
    #     };
    #   }
    # ];
    # Automatically hibernate after 10 min of suspend (lid closed, idle
    # timeout, menu, ...). Suspend is triggered from several places (logind
    # lid switch, noctalia's lockAndSuspend / idle timeout, `systemctl
    # suspend`), so instead of changing each caller we make the plain
    # suspend service itself do suspend-then-hibernate: after
    # HibernateDelaySec the RTC wakes the machine and it hibernates.
    systemd.sleep.settings.Sleep = {
      HibernateDelaySec = "10min";
      HibernateOnACPower = true;
    };
    services.logind.settings.Login.HandleLidSwitch = "suspend-then-hibernate";
    systemd.services.systemd-suspend.serviceConfig.ExecStart = [
      ""
      "${config.systemd.package}/lib/systemd/systemd-sleep suspend-then-hibernate"
    ];
    # Ensure power management is properly handled
    powerManagement = {
      enable = true;
    };
  };
}
