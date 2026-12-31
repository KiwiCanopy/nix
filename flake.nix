{
  description = "Packages and Home Manager modules for KiwiCanopy apps";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";

    # Module checks build real Home Manager configurations; the same
    # input keeps them hermetic.
    home-manager.url = "github:nix-community/home-manager";
  };

  outputs =
    {
      self,
      nixpkgs,
      home-manager,
    }:
    let
      inherit (nixpkgs) lib;
      systems = [ "aarch64-darwin" ];

      # Our apps are licensed BSL 1.1, which nixpkgs counts as
      # unfree. Allow exactly our own packages, nothing else.
      ours = [ "kiwidesk" ];
      pkgsFor =
        system:
        import nixpkgs {
          inherit system;
          overlays = [ self.overlays.default ];
          config.allowUnfreePredicate = p: builtins.elem (lib.getName p) ours;
        };
      forAll = f: lib.genAttrs systems (system: f (pkgsFor system));
    in
    {
      overlays.default = final: _prev: {
        kiwidesk = final.callPackage ./pkgs/kiwidesk {
          signedZipApp = final.callPackage ./lib/signed-zip-app.nix { };
        };
      };

      packages = forAll (pkgs: {
        inherit (pkgs) kiwidesk;
        default = pkgs.kiwidesk;
      });

      homeModules = {
        kiwidesk = import ./modules/home-manager/kiwidesk.nix self;
        default = self.homeModules.kiwidesk;
      };

      lib.kiwideskLua = import ./lib/kiwidesk-lua.nix { inherit lib; };

      checks = forAll (
        pkgs:
        {
          inherit (pkgs) kiwidesk;
          kiwidesk-lua = import ./tests/lua.nix { inherit pkgs; lua = self.lib.kiwideskLua; };
        }
        // import ./tests/home-manager.nix {
          inherit self pkgs;
          hmLib = home-manager.lib;
        }
      );
    };
}
