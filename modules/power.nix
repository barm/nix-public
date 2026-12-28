# `power.startWhenConnected`: start up when power is connected, also after a normal shutdown.
# nix-darwin has no option for it (`power.restartAfterPowerFailure` only covers a power cut while running).
{ config, lib, ... }:

{
  options.power.startWhenConnected = lib.mkEnableOption "starting up when power is connected";

  config = lib.mkIf config.power.startWhenConnected {
    system.activationScripts.postActivation.text = ''
      /usr/bin/pmset -a autorestartatconnect 1 || echo "warning: couldn't turn on start up when power is connected" >&2
    '';
  };
}
