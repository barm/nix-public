# Packages and nix-darwin modules for any Mac. Nothing here configures a machine: a config of your own
# imports what it wants and switches it on (README.md).
#
# This is a SHA-256 git repository, which Nix's github: fetcher can't pin, so fetch it as an archive tarball:
#   https://github.com/barm/nix-public/archive/<commit>.tar.gz
# Flake commands on a clone need a path: reference (`--flake path:$PWD`).
{
  description = "Packages and nix-darwin modules for Macs";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-26.11";
  };

  outputs = { self, nixpkgs }:
    let
      system = "aarch64-darwin";
      pkgs = nixpkgs.legacyPackages.${system};
    in
    {
      packages.${system} = {
        # rig from its GitHub release (pkgs/rig: version and hash live there).
        rig = pkgs.callPackage ./pkgs/rig { };

        # Sapling (sl), from Meta's release build.
        sapling = pkgs.callPackage ./pkgs/sapling { };

        # kicad-cli on PATH, from the installed KiCad app.
        kicad-cli = pkgs.callPackage ./pkgs/kicad-cli { };

        # The Matter server that Home Assistant uses, for macOS.
        matter-server = pkgs.callPackage ./pkgs/matter-server { };

        # Follow a UPS that another machine watches: upsmon and upsc, without the rest of NUT.
        nut-client = pkgs.callPackage ./pkgs/nut-client { };

        # darwin-switch and darwin-update, for Macs with nix-darwin.
        darwin-switch = pkgs.callPackage ./pkgs/darwin-switch { };
      };

      # nix-darwin modules. Importing one changes nothing until its option is set.
      darwinModules = {
        matter-server = ./modules/matter-server.nix;
        power = ./modules/power.nix;
        screen-sharing = ./modules/screen-sharing.nix;
        silent-audio = ./modules/silent-audio.nix;
        tailscale = ./modules/tailscale.nix;
        ups-monitor = ./modules/ups-monitor.nix;
      };
    };
}
