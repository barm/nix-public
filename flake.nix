# The shareable half of the Mac setup, as a Nix flake: the command-line tools every Mac gets, including rig
# from its GitHub release. Installed with plain Nix (no nix-darwin):
#
#   nix profile install "https://github.com/barm/nix-public/archive/main.tar.gz#tools"
#   nix profile upgrade --all
#
# This is a SHA-256 git repository, which Nix's github: fetcher can't pin, so it is fetched as an archive
# tarball. Flake commands on a clone need a path: reference (`--flake path:$PWD`).
{
  description = "Command-line tools for every Mac, and rig";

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

        # Bambu Lab's slicer, app and command line. Not part of `tools`: install it where it's wanted.
        bambu-studio = pkgs.callPackage ./pkgs/bambu-studio { };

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
