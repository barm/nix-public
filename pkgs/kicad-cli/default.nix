# kicad-cli on PATH, from the KiCad app installed from kicad.org (nixpkgs has no Mac build).
{ writeShellScriptBin }:

writeShellScriptBin "kicad-cli" ''
  exec /Applications/KiCad/KiCad.app/Contents/MacOS/kicad-cli "$@"
''
