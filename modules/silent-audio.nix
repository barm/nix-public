# Silent audio: a Mac that never plays sound, without its apps noticing. `silentAudio.enable = true;`
#
# BlackHole 2ch is a virtual Core Audio device (user-space HAL plug-in,
# no kernel extension). Pointing the default output and system-sounds
# output at it sends all audio to a device with no speaker. A launchd
# agent re-asserts the setting at login and every 60s, because macOS
# switches the default output when HDMI/Bluetooth devices appear.
#
# The plist goes in /Library/LaunchAgents (environment.launchAgents),
# so it runs in whichever account is logged in.
#
# The startup chime plays from the firmware, before any of this runs, so it has its own setting (kept in NVRAM).
#
# Caveat: apps with their own output picker can bypass the default.
{ config, lib, pkgs, ... }:

let
  cfg = config.silentAudio;
  blackhole = pkgs.blackhole.override { channel = "2ch"; };
in
{
  options.silentAudio = {
    enable = lib.mkEnableOption "sending all sound to a device with no speaker, and turning off the startup chime";
    label = lib.mkOption {
      type = lib.types.str;
      default = "local.silent-audio";
      description = "The launchd label of the agent that keeps the silent device selected.";
    };
  };

  config = lib.mkIf cfg.enable {
    environment.systemPackages = [ pkgs.switchaudio-osx ];

    system.startup.chime = false;

    # Core Audio only loads drivers that are real files in this folder, so copy BlackHole there instead of linking it.
    # The build leaves the bundle only partly signed; sign it again here. Only when it changed: loading it restarts
    # Core Audio, which cuts off sound for a moment.
    system.activationScripts.postActivation.text = ''
      hal=/Library/Audio/Plug-Ins/HAL
      marker=/var/db/nix-blackhole
      if [ ! -d "$hal/BlackHole2ch.driver" ] || [ "$(cat "$marker" 2>/dev/null)" != "${blackhole}" ]; then
        echo "installing BlackHole 2ch..."
        tmp=$(mktemp -d /var/tmp/blackhole.XXXXXX)
        if cp -R "${blackhole}$hal/BlackHole2ch.driver" "$tmp/" \
          && chmod -R u+w,go+rX "$tmp/BlackHole2ch.driver" \
          && /usr/bin/codesign --force --sign - "$tmp/BlackHole2ch.driver" \
          && /usr/bin/codesign --verify --strict "$tmp/BlackHole2ch.driver"; then
          mkdir -p "$hal"
          rm -rf "$hal/BlackHole2ch.driver"
          mv "$tmp/BlackHole2ch.driver" "$hal/"
          chown -R root:wheel "$hal/BlackHole2ch.driver"
          echo "${blackhole}" > "$marker"
          /usr/bin/killall coreaudiod || true
        else
          echo "warning: BlackHole was not installed" >&2
        fi
        rm -rf "$tmp"
      fi
    '';

    environment.launchAgents."${cfg.label}.plist".text = ''
      <?xml version="1.0" encoding="UTF-8"?>
      <!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
      <plist version="1.0">
      <dict>
        <key>Label</key>
        <string>${cfg.label}</string>
        <key>ProgramArguments</key>
        <array>
          <string>/bin/sh</string>
          <string>-c</string>
          <string>/run/current-system/sw/bin/SwitchAudioSource -t output -s "BlackHole 2ch" &gt;/dev/null 2&gt;&amp;1; /run/current-system/sw/bin/SwitchAudioSource -t system -s "BlackHole 2ch" &gt;/dev/null 2&gt;&amp;1; exit 0</string>
        </array>
        <key>RunAtLoad</key>
        <true/>
        <key>StartInterval</key>
        <integer>60</integer>
      </dict>
      </plist>
    '';
  };
}
