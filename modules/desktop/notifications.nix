# Desktop notifications: dunst, in Nord, at the top right under polybar.
{ config, lib, pkgs, ... }:
let
  inherit (import ../../lib { inherit lib; }) nord;
in
{
  config = lib.mkIf config.dotfiles.desktop.enable {
    home.packages = [ pkgs.libnotify ]; # notify-send

    services.dunst = {
      enable = true;
      iconTheme = {
        name = "Papirus-Dark";
        package = pkgs.papirus-nord;
      };
      settings = {
        global = {
          font = "JetBrainsMono Nerd Font 10";
          origin = "top-right";
          offset = "(12, 36)"; # below the bar
          width = 320;
          frame_width = 2;
          frame_color = nord.accent;
          separator_color = "frame";
          corner_radius = 6;
          padding = 10;
          horizontal_padding = 12;
          # Left-click closes, middle-click runs the action, right-click closes all
          mouse_left_click = "close_current";
          mouse_middle_click = "do_action, close_current";
          mouse_right_click = "close_all";
        };
        urgency_low = {
          background = nord.bg;
          foreground = nord.fg;
          timeout = 5;
        };
        urgency_normal = {
          background = nord.bg;
          foreground = nord.fg;
          timeout = 8;
        };
        urgency_critical = {
          background = nord.bg;
          foreground = nord.fg;
          frame_color = nord.red;
          timeout = 0;
        };
      };
    };
  };
}
