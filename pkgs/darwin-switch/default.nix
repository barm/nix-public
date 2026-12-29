# darwin-switch and darwin-update: README "Switching". Plain shell on top of nix, git and ssh, which they take from PATH,
# so they use the Mac's own Nix and Git settings.
{ lib, symlinkJoin, writeShellApplication }:

let
  command = name: writeShellApplication {
    inherit name;
    bashOptions = [ "errexit" "nounset" ];
    excludeShellChecks = [ "SC2016" "SC2029" ]; # text for the other Mac's shell and for Nix is quoted on purpose
    text = builtins.readFile ./common.sh + builtins.readFile (./. + "/${name}.sh");
  };
in
symlinkJoin {
  name = "darwin-switch";
  paths = [ (command "darwin-switch") (command "darwin-update") ];
  meta = {
    description = "Build a nix-darwin system, show what changes, ask, and activate it here or on another Mac";
    license = lib.licenses.mit;
    platforms = lib.platforms.darwin;
    mainProgram = "darwin-switch";
  };
}
