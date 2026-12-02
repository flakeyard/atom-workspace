# The option workspace.forbidToolConfigs and checks.workspace-tool-configs:
# fail when the project's source contains a configuration or ignore file
# declared by an imported atom's devShells.flakeyard-* fragment through
# passthru.flakeyard.toolConfigs (FY-0037, FY-0044).
{ warning }:
{
  config,
  lib,
  self,
  ...
}:
let
  inherit (config.workspace) forbidToolConfigs;
in
{
  _file = ./tool-configs.nix;

  options.workspace.forbidToolConfigs = lib.mkOption {
    type = lib.types.bool;
    default = false;
    description = ''
      Whether to define checks.workspace-tool-configs, which fails when the
      project's source contains any configuration or ignore file exported via
      passthru.flakeyard.toolConfigs on devShells.flakeyard-* fragments.
    '';
  };

  config.perSystem =
    { config, pkgs, ... }:
    let
      inherit (pkgs) lib;
      # The same fragments joined into devShells.default.
      fragments = lib.filterAttrs (name: _: lib.hasPrefix "flakeyard-" name) config.devShells;
      paths = lib.sort lib.lessThan (
        lib.unique (
          lib.concatMap (shell: shell.passthru.flakeyard.toolConfigs or [ ]) (lib.attrValues fragments)
        )
      );
      found = lib.filter (path: builtins.pathExists (self.outPath + "/${path}")) paths;
      # Constant empty substitutable derivation when clean, so unrelated edits
      # do not invalidate it; build-time failure when forbidden files exist, so
      # other checks still evaluate and run.
      check =
        if found == [ ] then
          pkgs.runCommand "workspace-tool-configs" {
            allowSubstitutes = true;
            preferLocalBuild = false;
          } "touch $out"
        else
          pkgs.runCommand "workspace-tool-configs"
            {
              allowSubstitutes = false;
              preferLocalBuild = true;
            }
            ''
              echo "atom-workspace: forbidden tool configuration files found:" >&2
              for path in ${lib.escapeShellArgs found}; do
                printf '  - %s\n' "$path" >&2
              done
              echo "Remove these files so the atom's default configuration applies (FY-0037, FY-0044)." >&2
              echo "Use the tool's inline comment syntax for local exceptions where supported." >&2
              exit 1
            '';
    in
    {
      checks = lib.mkIf forbidToolConfigs {
        workspace-tool-configs = warning lib check;
      };
    };
}
