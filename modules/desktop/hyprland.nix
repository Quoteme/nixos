{
  config,
  options,
  lib,
  pkgs,
  hyprlandPlugins,
  ...
}@inputs:
let
  inherit (builtins) pathExists readFile;
  inherit (lib.modules) mkIf;

  cfg = config.modules.desktop.hyprland;
in
{
  options.modules.desktop.hyprland =
    let
      inherit (lib.options) mkEnableOption mkOption;
      inherit (lib.types) nullOr path;
    in
    {
      enable = mkEnableOption "Enable the hyprland window manager";
    };

  config =
    with pkgs;
    mkIf cfg.enable {
      environment.systemPackages = [
        hyprpolkitagent
        nautilus
        sushi
        # turtle
        # nautilus-open-any-terminal
        cliphist
        wl-clipboard
        libnotify
        blueman
        networkmanagerapplet
        hypridle
        wayfreeze
        nwg-drawer
        swaybg
        swipe-guess
        waytrogen
        wtype
        wvkbd
        hyprshot
        grim
        tesseract
        slurp
        swappy
        jq
        libsecret
        gsettings-desktop-schemas
        dconf
        noctalia
        adw-gtk3
        nwg-look
        (pkgs.callPackage (import ../../pkgs/clipvault) { })
        # After resume (or a VT switch) aquamarine can lose the eDP-1 CRTC while
        # Hyprland still thinks the output is on -> black screen. Force a full
        # modeset once Hyprland's VT is in the foreground again.
        (writeShellScriptBin "hypr-resume-fix" ''
          exec 9>"''${XDG_RUNTIME_DIR:-/tmp}/hypr-resume-fix.lock"
          ${util-linux}/bin/flock -n 9 || exit 0
          vt="tty''${XDG_VTNR:-1}"
          until [ "$(cat /sys/class/tty/tty0/active)" = "$vt" ]; do sleep 0.5; done
          sleep 1.5
          hyprctl dispatch dpms off
          sleep 1
          hyprctl dispatch dpms on
          sleep 1
          hyprctl keyword monitor eDP-1,1920x1200@120,auto,1.0
          sleep 2
          hyprctl keyword monitor eDP-1,1920x1200@60,auto,1.0
          # the monitor rules above drop the rotation
          /etc/nixos/config/hyprland/autorotate.sh restore
        '')
      ];
      nix.settings = {
        substituters = [ "https://hyprland.cachix.org" ];
        trusted-substituters = [ "https://hyprland.cachix.org" ];
        trusted-public-keys = [
          "hyprland.cachix.org-1:a7pgxzMz7+chwVL3/pzj6jIBMioiJM7ypFP8PwtkuGc="
        ];
      };

      # Hyprland comes from its own flake and is built against that flake's (older)
      # glibc. Mesa is loaded into its process from /run/opengl-driver, so it must not
      # need a newer glibc ("GLIBC_2.43 not found" -> CBackend::create() failed).
      # The other way round is fine: newer programs can load the older mesa.
      hardware.graphics =
        let
          hyprPkgs =
            inputs.hyprland.inputs.nixpkgs.legacyPackages.${pkgs.stdenv.hostPlatform.system};
        in
        {
          package = hyprPkgs.mesa;
          package32 = hyprPkgs.pkgsi686Linux.mesa;
        };

      programs.dconf.enable = true;
      programs.gamescope = {
        enable = true;
        env = {
          __GLX_VENDOR_LIBRARY_NAME = "nvidia";
          __NV_PRIME_RENDER_OFFLOAD = "1";
          __VK_LAYER_NV_optimus = "NVIDIA_only";
        };
      };
      programs.hyprland = {
        # set the flake package
        package = inputs.hyprland.packages.${pkgs.stdenv.hostPlatform.system}.hyprland;
        # make sure to also set the portal package, so that they are in sync
        portalPackage =
          inputs.hyprland.packages.${pkgs.stdenv.hostPlatform.system}.xdg-desktop-portal-hyprland;
        enable = true;
        plugins = hyprlandPlugins;
        extraConfig = ''
          exec-once = ${pkgs.hyprpolkitagent}/libexec/hyprpolkitagent
          exec-once = wl-paste --type text --watch cliphist store # Stores only text data
          exec-once = wl-paste --type image --watch cliphist store # Stores only image data
          # PATH: routes its rotations through config/hyprland/autorotate.sh
          exec-once = env PATH=/etc/nixos/config/hyprland/iio-hyprland:$PATH iio-hyprland
          exec-once = noctalia
          exec-once = mullvad-gui
          exec-once = com.bitwarden.desktop
          source = /etc/nixos/config/hyprland/extra.conf
        '';
        # Whether to enable XWayland
        xwayland.enable = true;
        withUWSM = true;
      };
      programs.iio-hyprland.enable = true;
      programs.seahorse.enable = true;
      security.pam.services.greetd-password.enableGnomeKeyring = true;
      security.pam.services.greetd.enableGnomeKeyring = true;
      security.pam.services.login.enableGnomeKeyring = true;
      services.dbus.packages = [
        pkgs.dconf
      ];
      services.gnome.gnome-keyring.enable = true;
      services.logind.settings.Login = {
        HandlePowerKey = "ignore";
        HandlePowerKeyLongPress = "suspend-then-hibernate";
      };

      services.upower.enable = true;
      services.xserver.updateDbusEnvironment = true;
      system.userActivationScripts.hyprland = {
        text = ''
          mkdir -p "$HOME/.config/hyprpanel/"
          mkdir -p "$HOME/.config/hypr/"
          mkdir -p "$HOME/.config/rofi/"
          ln -sfn /etc/nixos/config/hyprland/hyprpanel/config.json "$HOME/.config/hyprpanel/config.json"
          ln -sfn /etc/nixos/config/hyprland/hypridle/hypridle.conf "$HOME/.config/hypr/hypridle.conf"
          ln -sfn /etc/nixos/config/rofi/config.rasi "$HOME/.config/rofi/config.rasi"
          ln -sfn /etc/nixos/config/rofi/theme.rasi "$HOME/.config/rofi/theme.rasi"
          ln -sfn /etc/nixos/config/noctalia/ "$HOME/.config/noctalia"
        '';
        deps = [ ];
      };
      xdg.portal = {
        enable = true;
        extraPortals = [ pkgs.xdg-desktop-portal-gtk ];
        config.hyprland = {
          default = [
            "hyprland"
            "gtk"
          ];
          # Route Secret portal explicitly to gnome-keyring via gtk
          "org.freedesktop.portal.Secret" = [ "gnome-keyring" ];
        };
      };
    };
}
