# Screen Sharing (VNC, port 5900). macOS only lets System Settings turn it on (General > Sharing >
# Screen Sharing): enabling the launchd service from the command line starts it, but clients get
# "Screen Sharing is not permitted". So this only checks on every switch and says what to do.
# Connect with vnc://<host>.local on the LAN, or vnc://<host> from a device running Tailscale.
{ config, lib, ... }:

{
  options.screenSharing.warnWhenOff = lib.mkEnableOption "a warning on every switch while Screen Sharing is off";

  config = lib.mkIf config.screenSharing.warnWhenOff {
    system.activationScripts.postActivation.text = ''
      if ! launchctl print system/com.apple.screensharing >/dev/null 2>&1; then
        echo "warning: Screen Sharing is off; turn it on in System Settings > General > Sharing" >&2
      fi
    '';
  };
}
