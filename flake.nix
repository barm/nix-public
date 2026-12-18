# The shareable half of the Mac setup, as a Nix flake: the command-line tools every Mac gets, and rig built
# from source. Installed with plain Nix (no nix-darwin):
#
#   nix profile install "https://github.com/barm/nix-public/archive/main.tar.gz#tools"
#   nix profile upgrade --all
#
# This repo and barm/rig are SHA-256 git repositories, which Nix's github: fetcher can't pin, so both are
# fetched as archive tarballs. Flake commands on a clone need a path: reference (`--flake path:$PWD`).
{
  description = "Command-line tools for every Mac, and rig";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-26.11";

    # To update rig: put the new full commit id here, then `nix flake update rig-src --flake path:$PWD`.
    rig-src.url = "tarball+https://github.com/barm/rig/archive/e2acfe10bc06f1557114342c75ff86ef26b565bb62b84cbaca83cd61e36556c7.tar.gz";
    rig-src.flake = false;
  };

  outputs = { self, nixpkgs, rig-src }:
    let
      system = "aarch64-darwin";
      pkgs = nixpkgs.legacyPackages.${system};
    in
    {
      packages.${system} = {
        rig = pkgs.callPackage ./pkgs/rig { rigSrc = rig-src; };

        # Everything a Mac gets. The zsh plugins and starship are used by the shell config the rig profile
        # writes (profile/everywhere.pkl, Everywhere.shell); pkl is rig's config language.
        tools = pkgs.buildEnv {
          name = "tools";
          paths = with pkgs; [
            git
            vim
            curl
            jq
            pkl
            self.packages.${system}.rig
            starship
            zsh-autosuggestions
            zsh-syntax-highlighting
            zsh-completions
          ];
          pathsToLink = [ "/bin" "/share" ];
        };

        default = self.packages.${system}.tools;
      };
    };
}
