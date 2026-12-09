{
  inputs = {
    self.submodules = true;

    obelisk.url = ./deps/obelisk;
    nix-haskell.follows = "obelisk/nix-haskell";

    nixpkgs.follows = "obelisk/nixpkgs";
    flake-compat.follows = "obelisk/flake-compat";
  };

  outputs = inputs@{ self, ... }:
    let nixpkgs = if inputs ? "nixpkgs" then inputs.nixpkgs else builtins.getFlake "nixpkgs";
        pkgsLib = nixpkgs;
        eachSystem = nixpkgs.lib.genAttrs nixpkgs.lib.systems.flakeExposed;
    in {
      legacyPackages = eachSystem (system:
        import ./default.nix { inherit system inputs; }
      );

      packages = eachSystem (system:
        let project = import ./default.nix { inherit system inputs; };
            localProject = import ./default.nix { inherit system inputs; localSettings = true; };
        in rec {
          # The deployed build: no Settings page.
          default = haskell-nix;
          haskell-nix = project.haskell-nix.serverExe.wasm;
          # The local build, for playtesting: with the Settings page.
          local = localProject.haskell-nix.serverExe.wasm;
          nixpkgs = project.nixpkgs.serverExe.js;
        });

      # The pure tests: `nix build .#checks.<system>.common-test`, `.renderer-test`, `.frontend-test` and `.frontend-test-local`.
      checks = eachSystem (system:
        let project = import ./default.nix { inherit system inputs; };
            localProject = import ./default.nix { inherit system inputs; localSettings = true; };
        in {
          common-test = project.haskell-nix.hsPkgs.common.checks.common-test;
          renderer-test = project.haskell-nix.hsPkgs.renderer.checks.renderer-test;
          # The page's two builds (ADR 0007), native: the deployed one and the
          # one with the Settings page.
          frontend-test = project.haskell-nix.hsPkgs.frontend.checks.frontend-test;
          frontend-test-local = localProject.haskell-nix.hsPkgs.frontend.checks.frontend-test;
        });

      devShells = eachSystem (system:
        let shells = import ./shell.nix { inherit system inputs; };
        in {
          default = shells.haskell-nix;
          inherit (shells) nixpkgs;
        });
    };

  nixConfig = {
    extra-substituters = [
      "https://cache.nixos.org"
      "https://nixcache.reflex-frp.org"
      "https://cache.iog.io"
    ];
    extra-trusted-public-keys = [
      "cache.nixos.org-1:6NCHdD59X431o0gWypbMrAURkbJ16ZPMQFGspcDShjY="
      "ryantrinkle.com-1:JJiAKaRv9mWgpVAz8dwewnZe0AzzEAzPkagE9SP5NWI=" # reflex-frp
      "hydra.iohk.io:f/Ea+s+dFdN+3Y/G+FDgSq+a5NEWhJGzdjvKNGv0/EQ="
    ];
    allow-import-from-derivation = "true";
  };
}
