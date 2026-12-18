# Aram's Dell Inspiron 7786, running Arch Linux (not NixOS)
{
  imports = [ ../modules ];

  home.username = "aram";
  home.homeDirectory = "/home/aram";
  home.stateVersion = "25.11"; # set once, never change it

  # Arch (non-NixOS) integration. This also turns on targets.genericLinux.gpu,
  # which lets Nix programs such as Alacritty use the GPU drivers. It needs a
  # one-time `sudo .../non-nixos-gpu-setup`; `home-manager switch` prints the
  # exact command when it's needed.
  targets.genericLinux.enable = true;

  dotfiles = {
    desktop.enable = true;
    # LightDM's files live outside $HOME here: `sudo lightdm-setup`
    lightdm.enable = true;
    # Desktop 9 goes to an external monitor while one is plugged in
    externalMonitor.desktops = [ "9" ];
    # Android emulators together: half the 8 CPU threads, at most 6 GB of
    # the 16 GB RAM (slowed and swapped above 5 GB). 4 GB was too little for
    # Android 17 with 3 GB of its own: it swapped until its system died
    # (the player's two-hop check, 2026-12-04).
    emulatorLimits = {
      enable = true;
      cpuQuota = "400%";
      memoryHigh = "5G";
      memoryMax = "6G";
    };

    # Samples memory and pressure to disk every 5 s, to find out what the
    # hard freezes (inputs dead, only the power button helps) come from
    freezeLog.enable = true;

    # The weather in polybar; Yerevan, from the time zone (Asia/Yerevan)
    weather = {
      enable = true;
      place = "Yerevan";
      latitude = 40.18;
      longitude = 44.51;
    };

    laptop = {
      enable = true;
      battery = "BAT0";
      adapter = "AC";
      backlight = "intel_backlight";
      display = "eDP-1";
      # 75-80 suits a laptop that is mostly plugged in
      dellChargeLimits = {
        enable = true;
        start = 75;
        end = 80;
      };
    };
  };
}
