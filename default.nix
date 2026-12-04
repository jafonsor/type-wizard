{ system ? builtins.currentSystem
, inputs ? import ./inputs.nix
# The local build (docs/adr/0007): the game with its Settings page.
, localSettings ? false
}:

let obelisk = import inputs.obelisk { inherit system inputs; };

in obelisk.project {
  imports = [ (import ./project.nix) ]
    # The cabal flag of frontend/frontend.cabal, for its native and wasm builds
    # alike, so the page the server renders matches the one the wasm builds.
    ++ (if localSettings
        then [ { haskell-nix.overrides = [ { packages.frontend.flags.local-settings = true; } ]; } ]
        else [ ]);
}
