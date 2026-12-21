{
  description = "Pi Roam server and CLI, with a Home Manager user service";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";

  outputs =
    { self, nixpkgs }:
    let
      inherit (nixpkgs) lib;
      forAllSystems = lib.genAttrs (builtins.attrNames (import ./platforms.nix));
      pkgsFor = system: nixpkgs.legacyPackages.${system};
    in
    {
      overlays.default = final: _: { pi-roam = final.callPackage ./package.nix { }; };
      homeManagerModules.default = import ./home-manager.nix;

      packages = forAllSystems (system: rec {
        pi-roam = (pkgsFor system).callPackage ./package.nix { };
        default = pi-roam;
      });

      checks = forAllSystems (
        system:
        let
          pkgs = pkgsFor system;
          package = self.packages.${system}.pi-roam;
        in
        {
          smoke = pkgs.runCommand "pi-roam-smoke" { } ''
            export HOME="$TMPDIR/home"
            mkdir -p "$HOME"
            ${lib.getExe package} paths --json > "$out"
            grep -q 'default' "$out"
            ${package}/lib/pi-roam/node/bin/esbuild --version
            ${package}/lib/pi-roam/pi-env/pi-env-${(import ./platforms.nix).${system}}/pi-env --version
          '';
        }
      );

      formatter = forAllSystems (system: (pkgsFor system).nixfmt-tree);
    };
}
