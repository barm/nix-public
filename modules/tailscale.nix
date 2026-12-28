# `tailscaleServices`: the Tailscale Services this Mac hosts. Needs `services.tailscale.enable`, and a Mac that has
# joined its tailnet (`sudo tailscale up`, once, by hand).
{ config, lib, pkgs, ... }:

let
  hosted = config.tailscaleServices;
  # `tailscale serve set-config` would take one file for all of this, but in 1.106 it can't put HTTPS in front of a plain
  # HTTP server, which is what most of ours are.
  serve = pkgs.writeShellScript "tailscale-services" ''
    set -eu
    PATH=${lib.makeBinPath [ config.services.tailscale.package pkgs.jq ]}:/usr/bin:/bin
    # Not connected yet (just booted, or not enrolled): launchd tries again in 30 seconds.
    tailscale status --peers=false >/dev/null || exit 1
    ${lib.concatStrings (lib.mapAttrsToList (name: endpoints: lib.concatMapStrings (e: ''
      tailscale serve --yes --service=svc:${name} ${e}
    '') endpoints) hosted)}
    # Whatever this Mac still hosts but the config no longer lists.
    tailscale serve status --json | jq -r '.Services // {} | keys[]' | while read -r service; do
      case " ${toString (map (n: "svc:${n}") (lib.attrNames hosted))} " in
        *" $service "*) ;;
        *) tailscale serve clear "$service" ;;
      esac
    done
  '';
in
{
  # Who may open a service, and which Macs may host it, is up to the tailnet's policy.
  options.tailscaleServices = lib.mkOption {
    type = lib.types.attrsOf (lib.types.listOf lib.types.str);
    default = { };
    example = { photos = [ "--https=443 http://127.0.0.1:2283" ]; };
    description = "The Tailscale Services this Mac hosts, each with its `tailscale serve` arguments, one per port.";
  };

  # Runs at boot and whenever the list changes, so enrolling a new Mac needs no serve commands.
  config.launchd.daemons.tailscale-services = lib.mkIf (hosted != { }) {
    # `command`, not ProgramArguments: nix-darwin then waits for /nix/store, which isn't mounted yet early in boot.
    command = "${serve}";
    serviceConfig = {
      RunAtLoad = true;
      KeepAlive.SuccessfulExit = false;
      ThrottleInterval = 30;
      StandardOutPath = "/var/log/tailscale-services.log";
      StandardErrorPath = "/var/log/tailscale-services.log";
    };
  };
}
