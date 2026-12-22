# Bambu Studio from its official Mac release (nixpkgs only builds it for Linux). The app is copied as signed
# and notarized by Bambu Lab; `bambu-studio` runs it, and also slices from the command line (see --help).
#
# To update: set version and build from the release's .dmg name, and hash to its sha256 in SRI form:
#   nix hash convert --hash-algo sha256 --to sri <sha256 from the release page>
{ lib, stdenvNoCC, fetchurl }:

stdenvNoCC.mkDerivation rec {
  pname = "bambu-studio";
  version = "02.09.02.65";
  build = "20261207204539";

  src = fetchurl {
    url = "https://github.com/bambulab/BambuStudio/releases/download/v${version}/Bambu_Studio_v${version}-${build}.dmg";
    hash = "sha256-nnt5o/ePoVE/yVIdtfjTi42WFAZgsxjN/peN9T4C8cg=";
  };

  # hdiutil is part of macOS; nixpkgs' undmg can't read every image format Bambu uses.
  unpackPhase = ''
    runHook preUnpack
    mnt=$(mktemp -d)
    /usr/bin/hdiutil attach -nobrowse -readonly -noautoopen -mountpoint "$mnt" "$src"
    trap '/usr/bin/hdiutil detach "$mnt" -force || true' EXIT
    cp -R "$mnt/BambuStudio.app" .
    /usr/bin/hdiutil detach "$mnt"
    trap - EXIT
    runHook postUnpack
  '';
  sourceRoot = ".";

  installPhase = ''
    runHook preInstall
    mkdir -p $out/Applications $out/bin
    cp -R BambuStudio.app $out/Applications/
    cat > $out/bin/bambu-studio <<SH
    #!/bin/sh
    exec "$out/Applications/BambuStudio.app/Contents/MacOS/BambuStudio" "\$@"
    SH
    chmod +x $out/bin/bambu-studio
    runHook postInstall
  '';

  # Leave the app as released: changing it would invalidate its code signature.
  dontFixup = true;

  meta = with lib; {
    description = "Bambu Lab's slicer";
    homepage = "https://github.com/bambulab/BambuStudio";
    license = licenses.agpl3Plus;
    platforms = [ "aarch64-darwin" ];
    sourceProvenance = [ sourceTypes.binaryNativeCode ];
    mainProgram = "bambu-studio";
  };
}
