# Shut down when a UPS that another machine watches runs low. That machine (a NAS, say) has the UPS's USB cable and shares
# its status with NUT (Network UPS Tools); this Mac only follows it.
#
# It shuts down when the other machine says it is about to, when the battery is low, or when the other machine disappears
# while the power is out. A short outage, or losing contact while the power is on, does nothing.
#
# `upsc <ups>` shows the status. `sudo pkill -USR1 -u nobody upsmon` makes it shut down for real, as a test. (`upsmon -c fsd`
# needs a PID file, and it writes none in the foreground.)
{ config, lib, pkgs, ... }:

let
  cfg = config.services.ups-monitor;
  nut-client = pkgs.callPackage ../pkgs/nut-client { };
  conf = pkgs.writeTextDir "upsmon.conf" ''
    MONITOR ${cfg.ups} 1 ${cfg.user} ${cfg.password} secondary
    MINSUPPLIES 1
    SHUTDOWNCMD "/sbin/shutdown -h now"
    # The part that talks to the network; only the part that shuts down stays root.
    RUN_AS_USER nobody
    POLLFREQ 5
    POLLFREQALERT 5
    DEADTIME ${toString cfg.lostContactSeconds}
    FINALDELAY 0
  '';
in
{
  options.services.ups-monitor = {
    enable = lib.mkEnableOption "shutting down when a UPS on another machine runs low";
    ups = lib.mkOption {
      type = lib.types.str;
      example = "ups@nas.local";
      description = "The UPS, as name@address. Use an address that still works in a power cut.";
    };
    user = lib.mkOption {
      type = lib.types.str;
      default = "upsmon";
      description = "The NUT user on the other machine.";
    };
    password = lib.mkOption {
      type = lib.types.str;
      description = "Its password. Anyone on this Mac can read it in the Nix store, so use one that is for nothing else.";
    };
    lostContactSeconds = lib.mkOption {
      type = lib.types.ints.between 15 600;
      default = 15;
      description = "How long the other machine may be unreachable during an outage before this Mac shuts down.";
    };
    logFile = lib.mkOption {
      type = lib.types.str;
      default = "/var/log/ups-monitor.log";
      description = "Where it logs outages and lost contact.";
    };
  };

  config = lib.mkIf cfg.enable {
    environment.systemPackages = [ nut-client ];

    launchd.daemons.ups-monitor = {
      # `command`, not ProgramArguments: nix-darwin then waits for /nix/store, which isn't mounted yet early in boot.
      command = "${nut-client}/bin/upsmon -F";
      serviceConfig = {
        EnvironmentVariables.NUT_CONFPATH = "${conf}";
        RunAtLoad = true;
        KeepAlive = true;
        StandardOutPath = cfg.logFile;
        StandardErrorPath = cfg.logFile;
      };
    };
  };
}
