{
  # The only input is lib-atom, which the atom pins in its own flake.lock;
  # consumers neither declare nor follow it (FY-0017, FY-0040). The atom
  # imports no upstream module: it wires git-hooks.nix and treefmt-nix only
  # when the project imports them.
  inputs.lib-atom.url = "git+https://github.com/flakeyard/lib-atom?ref=v0&rev=f6f32a02f946b71c8ff6ead485957378f76a007f&shallow=1";

  outputs = inputs: { flakeModules.default = import ./nix inputs; };
}
