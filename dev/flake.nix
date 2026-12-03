{
  description = "atom-workspace: the tests of the atom and the checks of this repository.";

  inputs = {
    nixpkgs.url = "git+https://github.com/NixOS/nixpkgs?ref=nixos-26.11&rev=3fa8acbc070dd90e4fca0ddf94ed5d7a891c889b&shallow=1";
    flake-parts = {
      url = "git+https://github.com/hercules-ci/flake-parts?ref=main&rev=ea2630b7470978622c7689a1ff75d2b389175399&shallow=1";
      inputs.nixpkgs-lib.follows = "nixpkgs";
    };
    git-hooks = {
      url = "git+https://github.com/cachix/git-hooks.nix?ref=master&rev=26f3f17f0d64137a569aa30ad953a59ab6662be2&shallow=1";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    treefmt-nix = {
      url = "git+https://github.com/numtide/treefmt-nix?ref=main&rev=36bb2486e0426bb2b4bee60f62378aa45f8a74e2&shallow=1";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    atom-data-formats = {
      url = "git+https://github.com/flakeyard/atom-data-formats?ref=v0&rev=ec8a3ea9844ede73572b46fe21df27fd882417bb&shallow=1";
      inputs.treefmt-nix.follows = "treefmt-nix";
      inputs.git-hooks.follows = "git-hooks";
    };
    atom-markdown = {
      url = "git+https://github.com/flakeyard/atom-markdown?ref=v0&rev=fad5a22ad9af0e7772a6fe237256f42547e10850&shallow=1";
      inputs.treefmt-nix.follows = "treefmt-nix";
      inputs.git-hooks.follows = "git-hooks";
    };
    atom-nix = {
      url = "git+https://github.com/flakeyard/atom-nix?ref=v0&rev=c591b0716c9fe3f16074637e63ee9128e602ee6a&shallow=1";
      inputs.treefmt-nix.follows = "treefmt-nix";
      inputs.git-hooks.follows = "git-hooks";
    };
    atom-shell = {
      url = "git+https://github.com/flakeyard/atom-shell?ref=v0&rev=912d34e8313d5d300c49c6484466bbcb396aab46&shallow=1";
      inputs.treefmt-nix.follows = "treefmt-nix";
      inputs.git-hooks.follows = "git-hooks";
    };
    atom-text = {
      url = "git+https://github.com/flakeyard/atom-text?ref=v0&rev=68467987a5d8db04681d587ffaa2d9aa755a4f62&shallow=1";
      inputs.git-hooks.follows = "git-hooks";
    };
    atom-workflows = {
      url = "git+https://github.com/flakeyard/atom-workflows?ref=v0&rev=84dda71cdf2d8c4cf9aa8ad0fd59bf0905f0884a&shallow=1";
      inputs.git-hooks.follows = "git-hooks";
    };
    import-tree.url = "git+https://github.com/vic/import-tree?ref=main&rev=eb1b52eaecc57f7c136d07ae8a93e724dfecac46&shallow=1";
  };

  outputs =
    inputs:
    let
      # The root of the repository; every other file reaches it as the module
      # argument root.
      root = ../.;
      systems = [
        "x86_64-linux"
        "aarch64-linux"
      ];
      # The loader of lib-atom (FY-0040): the source of the revision that the
      # atom's root flake.lock pins, so that the atom has one pin of it.
      lock = builtins.fromJSON (builtins.readFile (root + "/flake.lock"));
      lib-atom-source = builtins.fetchTree lock.nodes.${lock.nodes.root.inputs.lib-atom}.locked;
      lib-atom = (import (lib-atom-source + "/flake.nix")).outputs { };
      # The atom as a consumer gets it: its flake's outputs with its own
      # lib-atom, unless given. An input path:.. would leave the directory of
      # this flake, which the pin form of action-flake-lock forbids for path
      # inputs.
      atomFor = given: (import (root + "/flake.nix")).outputs ({ inherit lib-atom; } // given);
      # The helpers of the tests, from the same revision of lib-atom.
      testing = import (lib-atom-source + "/internal/testing") {
        inherit inputs root systems;
        atom = atomFor;
        lib-atom = lib-atom.lib;
      };
    in
    inputs.flake-parts.lib.mkFlake
      {
        # The project is the whole repository, not dev/.
        inputs = inputs // {
          self = inputs.self // {
            outPath = root;
          };
        };
      }
      {
        inherit systems;
        imports = [
          inputs.git-hooks.flakeModule
          inputs.treefmt-nix.flakeModule
          inputs.atom-data-formats.flakeModules.default
          inputs.atom-markdown.flakeModules.default
          inputs.atom-nix.flakeModules.default
          inputs.atom-shell.flakeModules.default
          inputs.atom-text.flakeModules.default
          inputs.atom-workflows.flakeModules.default
          (atomFor { }).flakeModules.default
          # Every file under nix/ is a flake-parts module.
          (inputs.import-tree ./nix)
        ];
        _module.args = {
          inherit root testing;
          inherit (testing) facts fixture;
        };
      };
}
