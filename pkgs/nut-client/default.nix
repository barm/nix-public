# upsmon and upsc from NUT (Network UPS Tools): what a Mac needs to follow a UPS that another machine watches. The nut in
# nixpkgs has drivers for every UPS and a web page that draws graphs, and with those some 40 other packages.
{ lib, stdenv, nut, pkg-config }:

stdenv.mkDerivation {
  pname = "nut-client";
  inherit (nut) version src;

  nativeBuildInputs = [ pkg-config ];

  configureFlags = [
    "--without-all"
    "--without-ssl"
    "--with-drivers=dummy-ups" # it wants at least one; it isn't installed
    "--without-python"
    "--without-python2"
    "--without-python3"
    "--without-nut-scanner"
    "--with-docs=no"
    "--with-user=nobody"
    "--with-group=nobody"
  ];
  enableParallelBuilding = true;

  buildPhase = ''
    runHook preBuild
    make -j$NIX_BUILD_CORES -C include
    make -j$NIX_BUILD_CORES -C common
    make -j$NIX_BUILD_CORES -C clients upsmon upsc
    runHook postBuild
  '';
  # Through libtool, which puts the final path of the library in the programs.
  installPhase = ''
    runHook preInstall
    make -C clients install-libLTLIBRARIES
    mkdir -p $out/bin
    ./libtool --mode=install install -m 755 clients/upsmon clients/upsc $out/bin/
    rm -f $out/lib/*.la $out/lib/*.a
    runHook postInstall
  '';

  doInstallCheck = true;
  installCheckPhase = ''
    $out/bin/upsc -V
    $out/bin/upsmon -V
  '';

  meta = {
    description = "The parts of NUT that follow a UPS on another machine: upsmon and upsc";
    inherit (nut.meta) homepage license;
    platforms = lib.platforms.darwin;
    mainProgram = "upsmon";
  };
}
