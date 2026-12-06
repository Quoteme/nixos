{ attrs, ... }: {
  imports = [ attrs.xremap-flake.nixosModules.default ];
  # Fallback in case xremap still dies (e.g. device churn on resume).
  systemd.user.services.xremap.serviceConfig = {
    Restart = "on-failure";
    RestartSec = 1;
  };
  services = {
    xremap = {
      serviceMode = "user";
      # withHypr = true;
      userName = "luca";
      # The hibernation keyboard-backlight fix (asusROGFlowX13.nix) rebinds
      # hid-asus on resume, which removes and re-creates the N-KEY input
      # device. Without --watch=device xremap exits ("No device was selected")
      # because the keyboard is gone for a moment, and never comes back.
      watch = true;
    };

    xremap.config.modmap = [{
      name = "Better Vim bindings";
      application = { "not" = [ "blender" ]; };
      remap = {
        # "CAPSLOCK" = {
        #   held = "KEY_FINANCE";
        #   alone = "ESC";
        #   alone_timeout_millis = 500;
        # };
        "CAPSLOCK" = "ESC";
        "FN" = {
          held = "FN";
          alone = "KEY_FINANCE";
          alone_timeout_millis = 250;
        };
        "LEFTALT" = {
          held = "LEFTALT";
          alone = "KEY_CONNECT";
          alone_timeout_millis = 250;
        };
        "LEFTCTRL" = {
          held = "LEFTCTRL";
          alone = "KEY_SPORT";
          alone_timeout_millis = 250;
        };
        "RIGHTCTRL" = {
          held = "RIGHTCTRL";
          alone = "KEY_SHOP";
          alone_timeout_millis = 250;
        };
        "RIGHTALT" = {
          held = "RIGHTALT";
          alone = "KEY_FINANCE";
          alone_timeout_millis = 250;
        };
        "KEY_LEFTMETA" = {
          held = "KEY_LEFTMETA";
          alone = "KEY_HP";
          alone_timeout_millis = 500;
        };
      };
    }];

    xremap.config.keymap = [{
      name = "Better Vim bindings";
      remap = {
        # slash key "/"
        "KEY_CONNECT" = "SHIFT-7";
        # backslash key "\"
        "KEY_FINANCE" = "RIGHTALT-MINUS";
        # Open square brace key "["
        "KEY_SPORT" = "RIGHTALT-8";
        # Closed square brace key "]"
        "KEY_SHOP" = "RIGHTALT-9";
        # Open curly brace key "{"
        "SHIFT-KEY_CONNECT" = "RIGHTALT-7";
        # Closed curly brace key "}"
        "SHIFT-KEY_FINANCE" = "RIGHTALT-0";
        # Open brace key "("
        "SHIFT-KEY_HP" = "SHIFT-8";
        # simpler $
        "SHIFT-SPACE" = "SHIFT-4";
        # simpler :
        "KEY_HP" = "SHIFT-KEY_DOT";
        # simpler #
        "LEFTCTRL-KEY_SHOP" = "KEY_102ND";
        # simplter %
        "LEFTCTRL-KEY_CONNECT" = "SHIFT-5";
      };
    }];
  };
}
