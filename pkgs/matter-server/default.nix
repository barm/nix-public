# The Open Home Foundation's Matter server, which Home Assistant talks to Matter devices through. nixpkgs has it for Linux
# only; it runs on macOS too, where Bluetooth doesn't need udev.
{ lib, matterjs-server }:

(matterjs-server.override { udev = null; }).overrideAttrs (old: {
  buildInputs = [ ];
  meta = old.meta // { platforms = lib.platforms.linux ++ [ "aarch64-darwin" ]; };
})
