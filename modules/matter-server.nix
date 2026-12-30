# The Matter server, at boot: Home Assistant controls Matter devices through it. It has to be on the devices' own network,
# with IPv6, so it runs on the Mac itself even where Home Assistant is in a container or VM.
#
# It only answers this Mac, because it has no password: a VM that reaches the Mac's 127.0.0.1 (Lima, Colima) can still use it.
# In Home Assistant, add the Matter integration with ws://<this Mac>:5580/ws.
{ config, lib, pkgs, ... }:

let
  cfg = config.services.matter-server;
  package = pkgs.callPackage ../pkgs/matter-server { };

  # The server locks each part of its storage with matter.lock, and names itself by process id in matter.pid beside it. After
  # a power cut both are still there, and it takes the lock as held if any process now has that id, so it can never start
  # again (matter-js/matter.js#3945). So first clear the locks whose owner isn't a Matter server. A real one keeps its locks:
  # two must never share the storage.
  start = pkgs.writeShellScript "matter-server-start" ''
    /usr/bin/find ${lib.escapeShellArg cfg.storagePath} -name matter.pid -type f | while IFS= read -r file; do
      read -r pid _ < "$file"
      if [[ $(/bin/ps -p "$pid" -o comm=) == */node && $(/bin/ps -p "$pid" -o command=) == *MatterServer.js* ]]; then
        continue
      fi
      echo "Clearing a lock left by process $pid: $file"
      /bin/rm -f "$file" "''${file%.pid}.lock"
    done
    exec ${lib.escapeShellArgs [
      (lib.getExe package)
      "--listen-address" "127.0.0.1"
      "--primary-interface" cfg.interface
      "--storage-path" cfg.storagePath
    ]}
  '';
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
    command = "${start}";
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
