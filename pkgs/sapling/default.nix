# Sapling (sl) from Meta's macOS release build: nixpkgs' sapling is stuck on 0.2.20250521. The release is a
# Homebrew bottle, so its library paths are pointed at Nix's libraries instead. To update, change the version
# and hash (`gh api repos/facebook/sapling/releases` lists both).
{ lib, stdenvNoCC, fetchurl, cctools, darwin, python312, openssl_3_5, libssh2 }:

stdenvNoCC.mkDerivation rec {
  pname = "sapling";
  version = "0.2.20261103-145137+6282ac56";

  src = fetchurl {
    url = "https://github.com/facebook/sapling/releases/download/${lib.escapeURL version}/sapling-${lib.escapeURL version}.arm64_sequoia.bottle.tar.gz";
    name = "sapling.tar.gz";
    sha256 = "cce2367f911f4f0d3f8d92617af875b27301613c5afd95a16b6b25c076ed51b9";
  };

  nativeBuildInputs = [ cctools darwin.sigtool ];
  dontConfigure = true;
  dontBuild = true;
  dontStrip = true;

  unpackPhase = "tar -xzf $src";

  installPhase = ''
    root=$(dirname "$(dirname "$(find . -path '*/bin/sl' -type f)")")
    mkdir -p $out
    cp -R "$root/bin" "$root/lib" $out/
    chmod -R u+w $out
    for old in $(otool -L $out/bin/sl | awk 'NR > 1 { print $1 }'); do
      case "$old" in
        */Versions/3.12/Python) new=${python312}/lib/libpython3.12.dylib ;;
        *libssh2*) new=${lib.getLib libssh2}/lib/libssh2.1.dylib ;;
        *libssl.3*) new=${lib.getLib openssl_3_5}/lib/libssl.3.dylib ;;
        *libcrypto.3*) new=${lib.getLib openssl_3_5}/lib/libcrypto.3.dylib ;;
        /usr/lib/*|/System/*) continue ;;
        *) echo "unexpected library: $old"; exit 1 ;;
      esac
      install_name_tool -change "$old" "$new" $out/bin/sl
    done
    codesign -f -s - $out/bin/sl
  '';

  meta = {
    description = "Sapling source control, from the official release build";
    homepage = "https://sapling-scm.com";
    license = lib.licenses.gpl2Only;
    platforms = [ "aarch64-darwin" ];
    mainProgram = "sl";
  };
}
