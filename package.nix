{
  lib,
  stdenv,
  stdenvNoCC,
  fetchurl,
  patchelf,
  runtimeShell,
}:
let
  manifest = lib.importJSON ./sources.json;
  platforms = import ./platforms.nix;
  platform = platforms.${stdenv.hostPlatform.system};
  fetchPiece =
    piece:
    fetchurl {
      url = "https://dl.earendil.com/pi-roam/stable/files/${piece.file}";
      inherit (piece) sha256;
    };
  server = fetchPiece manifest.pieces.pi-roam;
  node = fetchPiece manifest.pieces.node.${platform};
  # The SSH plugin sends these executables to remote machines, not just this host.
  daemons = map fetchPiece (builtins.attrValues manifest.pieces.piEnv);
in
assert manifest.format == 2;
stdenvNoCC.mkDerivation {
  pname = "pi-roam";
  version = manifest.build;

  dontUnpack = true;
  dontConfigure = true;
  dontBuild = true;
  # Generic fixups would also rewrite binaries intended for remote hosts.
  dontFixup = true;
  nativeBuildInputs = lib.optional stdenv.hostPlatform.isLinux patchelf;

  installPhase = ''
    runHook preInstall
    root="$out/lib/pi-roam"
    mkdir -p "$out/bin" "$root/node" "$root/pi-env"
    tar -xzf ${server} -C "$root"
    tar -xzf ${node} -C "$root/node"
    for archive in ${lib.escapeShellArgs daemons}; do
      tar -xzf "$archive" -C "$root/pi-env"
    done

    # Only Node uses the host ELF loader. Keep the static SSH payloads portable.
    ${lib.optionalString stdenv.hostPlatform.isLinux ''
      patchelf --set-interpreter '${stdenv.cc.bintools.dynamicLinker}' \
        --set-rpath '$ORIGIN/../lib:${lib.makeLibraryPath [ stdenv.cc.cc.lib ]}' \
        "$root/node/bin/node"
    ''}

    # Use the immutable build path rather than looking up the installer's current symlink.
    cat > "$out/bin/pi-roam" <<EOF
    #!${runtimeShell}
    exec "$root/node/bin/node" "$root/node_modules/@earendil-works/pi-roam/dist/pi-roam.js" "\$@"
    EOF
    chmod +x "$out/bin/pi-roam"
    runHook postInstall
  '';

  meta = {
    description = "Pi Roam server and command-line interface";
    homepage = "https://pi.dev/roam";
    mainProgram = "pi-roam";
    platforms = builtins.attrNames platforms;
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
  };
}
