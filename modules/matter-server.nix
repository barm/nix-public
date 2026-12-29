# The Matter server, at boot: Home Assistant controls Matter devices through it. It has to be on the devices' own network,
# with IPv6, so it runs on the Mac itself even where Home Assistant is in a container or VM.
#
# It only answers this Mac, because it has no password: a VM that reaches the Mac's 127.0.0.1 (Lima, Colima) can still use it.
# In Home Assistant, add the Matter integration with ws://<this Mac>:5580/ws.
{ config, lib, pkgs, ... }:

let
  cfg = config.services.matter-server;
  package = pkgs.callPackage ../pkgs/matter-server { };
in
{
  options.services.matter-server = {
    enable = lib.mkEnableOption "the Matter server";
    user = lib.mkOption {
      type = lib.types.str;
      description = "The account it runs as.";
    };
    storagePath = lib.mkOption {
      type = lib.types.str;
      description = "Where it keeps its keys and the devices it is paired with. Losing this means pairing every device again.";
    };
    interface = lib.mkOption {
      type = lib.types.str;
      default = "en0";
      description = "The network interface the Matter devices are reached through.";
    };
    logFile = lib.mkOption {
      type = lib.types.str;
      description = "Where it logs.";
    };
  };

  config.launchd.daemons.matter-server = lib.mkIf cfg.enable {
    # `command`, not ProgramArguments: nix-darwin then waits for /nix/store, which isn't mounted yet early in boot.
    command = lib.escapeShellArgs [
      (lib.getExe package)
      "--listen-address" "127.0.0.1"
      "--primary-interface" cfg.interface
      "--storage-path" cfg.storagePath
    ];
    serviceConfig = {
      UserName = cfg.user;
      EnvironmentVariables.MATTER_LOG_FORMAT = "plain";
      RunAtLoad = true;
      KeepAlive = true;
      StandardOutPath = cfg.logFile;
      StandardErrorPath = cfg.logFile;
      Umask = 63; # 077: the storage holds the keys to the devices
    };
  };
}
