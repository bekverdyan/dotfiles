# A flight recorder for whole-system freezes that end in a power-button
# reset. journald syncs to disk only every few minutes, so the last minutes
# before such a reset are lost. Every few seconds this samples memory, swap,
# pressure (PSI) and the top processes into
# ~/.local/state/freeze-log/current.log and syncs it to disk, so the
# moments before a freeze survive. Read the end of the previous boot's log:
#   tail -n 200 ~/.local/state/freeze-log/current.log
{ config, lib, pkgs, ... }:
let
  cfg = config.dotfiles.freezeLog;
  ps = "${pkgs.procps}/bin/ps";
  dir = "${config.xdg.stateHome}/freeze-log";

  recorder = pkgs.writeShellScript "freeze-log" ''
    mkdir -p ${dir}
    log=${dir}/current.log
    echo "=== boot $(cat /proc/sys/kernel/random/boot_id) $(date -Is)" >>"$log"
    while :; do
      # Keep two files of at most ~5 MB each (about a day each)
      if [ "$(stat -c %s "$log" 2>/dev/null || echo 0)" -gt 5000000 ]; then
        mv "$log" ${dir}/previous.log
      fi
      {
        echo "--- $(date -Is) load $(cut -d' ' -f1-3 /proc/loadavg)"
        awk '/^(MemAvailable|SwapFree|Dirty|Writeback):/ {printf "%s %d MB  ", $1, $2/1024} END {print ""}' /proc/meminfo
        for r in memory io cpu; do
          echo "psi $r $(head -n1 /proc/pressure/$r)"
        done
        ${ps} -eo pid,rss,pcpu,comm --sort=-rss --no-headers | head -n 6 |
          awk '{printf "mem %6d MB %5s%% %s (%s)\n", $2/1024, $3, $4, $1}'
        ${ps} -eo pid,rss,pcpu,comm --sort=-pcpu --no-headers | head -n 3 |
          awk '{printf "cpu %6d MB %5s%% %s (%s)\n", $2/1024, $3, $4, $1}'
      } >>"$log"
      # Straight to disk: this is what a power-button reset would lose
      sync -d "$log"
      sleep ${toString cfg.interval}
    done
  '';
in
{
  options.dotfiles.freezeLog = {
    enable = lib.mkEnableOption "a log of memory, pressure and top processes that survives a hard reset";
    interval = lib.mkOption {
      type = lib.types.ints.positive;
      default = 5;
      description = "Seconds between samples.";
    };
  };

  config = lib.mkIf cfg.enable {
    systemd.user.services.freeze-log = {
      Unit.Description = "Record memory and pressure for freeze diagnosis";
      Service = {
        ExecStart = "${recorder}";
        Restart = "always";
      };
      Install.WantedBy = [ "default.target" ];
    };
  };
}
