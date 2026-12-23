# rig from its GitHub release: the arm64 binary barm/rig's release workflow builds, tests and attests
# (ad-hoc signed, like any arm64 build). No Rust toolchain needed.
#
# To update: set version, and hash to the release's .sha256 file in SRI form:
#   nix hash convert --hash-algo sha256 --to sri "$(curl -fsSL <tarball URL>.sha256 | cut -d' ' -f1)"
{ lib, stdenvNoCC, fetchurl }:

stdenvNoCC.mkDerivation rec {
  pname = "rig";
  version = "0.3.0";

  src = fetchurl {
    url = "https://github.com/barm/rig/releases/download/v${version}/rig-aarch64-apple-darwin.tar.gz";
    hash = "sha256-pcVFGmHRYqkhT+GPIGCVy1S4yT3Bb0xIo4wEXRdB+TE=";
  };

  sourceRoot = ".";

  installPhase = ''
    runHook preInstall
    install -Dm755 rig $out/bin/rig
    install -Dm644 -t $out/share/doc/rig README.md LICENSE-MIT LICENSE-APACHE
    runHook postInstall
  '';

  # Leave the binary as released: stripping would invalidate its code signature.
  dontFixup = true;

  meta = with lib; {
    description = "Declarative configuration for Macs, in Pkl";
    homepage = "https://github.com/barm/rig";
    license = with licenses; [ mit asl20 ];
    platforms = [ "aarch64-darwin" ];
    sourceProvenance = [ sourceTypes.binaryNativeCode ];
    mainProgram = "rig";
  };
}
