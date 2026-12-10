{
  description = "Ostov — universal architecture gate: typed relations, verdict lattice";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/e94cb152ed51bd6e24eb4a41f1460252beb52cd2";
    flake-utils.url = "github:numtide/flake-utils";
  };

  outputs = { self, nixpkgs, flake-utils }:
    flake-utils.lib.eachDefaultSystem (system:
      let
        pkgs = import nixpkgs { inherit system; };
        ocamlPackages = pkgs.ocamlPackages;
        siteLibs = pkg:
          "${pkg}/lib/ocaml/${ocamlPackages.ocaml.version}/site-lib";
        ocamlPath = pkgs.lib.concatMapStringsSep ":" siteLibs [
          ocamlPackages.yojson
          ocamlPackages.digestif
          ocamlPackages.eqaf
        ];
      in {
        devShells.default = pkgs.mkShell {
          packages = [
            ocamlPackages.ocaml
            ocamlPackages.dune_3
            ocamlPackages.yojson
            ocamlPackages.digestif
            ocamlPackages.eqaf
          ];
          shellHook = ''
            export OCAMLPATH="${ocamlPath}"
          '';
        };
      });
}
