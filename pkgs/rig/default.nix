# rig, built from a barm/rig source tree. The version comes from its Cargo.toml.
{ lib, rustPlatform, rigSrc }:

rustPlatform.buildRustPackage {
  pname = "rig";
  version = (lib.importTOML "${rigSrc}/Cargo.toml").package.version;

  src = rigSrc;
  cargoLock.lockFile = "${rigSrc}/Cargo.lock";

  # No framework buildInputs: the default Darwin SDK ships every framework rig links.

  meta = with lib; {
    description = "Declarative configuration for Macs, in Pkl";
    homepage = "https://github.com/barm/rig";
    license = with licenses; [ mit asl20 ];
    platforms = [ "aarch64-darwin" ];
    mainProgram = "rig";
  };
}
