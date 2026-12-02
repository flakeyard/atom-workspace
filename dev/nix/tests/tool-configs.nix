# workspace.forbidToolConfigs and checks.workspace-tool-configs (FY-0044):
# absent by default, constant empty substitutable check when clean, failing
# check listing every deduplicated forbidden path from devShells.flakeyard-*
# fragments (and ignoring other shells) when forbidden files exist.
{
  facts,
  fixture,
  root,
  ...
}:
{
  perSystem =
    { pkgs, system, ... }:
    let
      inherit (pkgs) lib;
      shellWith = name: toolConfigs: {
        perSystem =
          { pkgs, ... }:
          {
            devShells.${name} = pkgs.mkShellNoCC {
              passthru.flakeyard = lib.optionalAttrs (toolConfigs != null) { inherit toolConfigs; };
            };
          };
      };
      fragments = [
        (shellWith "flakeyard-a" [
          "a.conf"
          "missing.conf"
        ])
        (shellWith "flakeyard-b" [
          "a.conf"
          "nested/b.conf"
        ])
        (shellWith "flakeyard-empty" null)
        (shellWith "other" [ "other.conf" ])
      ];
      project =
        {
          source,
          forbid ? true,
          modules ? fragments,
        }:
        fixture {
          inherit source;
          module = {
            imports = modules;
          }
          // lib.optionalAttrs forbid { workspace.forbidToolConfigs = true; };
        };
      cleanDir = root + "/dev/fixtures/tool-configs-clean";
      forbiddenDir = root + "/dev/fixtures/tool-configs-forbidden";

      disabled = project {
        source = forbiddenDir;
        forbid = false;
      };
      cleanA = project { source = cleanDir; };
      cleanB = project { source = root; };
      cleanOtherPaths = project {
        source = cleanDir;
        modules = [ (shellWith "flakeyard-c" [ "nonexistent.yml" ]) ];
      };
      forbidden = project { source = forbiddenDir; };

      cleanCheck = cleanA.checks.${system}.workspace-tool-configs;
      forbiddenCheck = forbidden.checks.${system}.workspace-tool-configs;
      failure = pkgs.testers.testBuildFailure forbiddenCheck;
      assertions = facts pkgs "test-tool-configs-facts" {
        "default is false" = !disabled.debug.workspace.forbidToolConfigs;
        "disabled: no checks.workspace-tool-configs" =
          !(disabled.checks.${system} ? workspace-tool-configs);
        "enabled and clean: check is defined" = cleanA.checks.${system} ? workspace-tool-configs;
        "clean check is substitutable" = cleanCheck.allowSubstitutes && !cleanCheck.preferLocalBuild;
        "clean check does not depend on source" =
          cleanCheck.drvPath == cleanB.checks.${system}.workspace-tool-configs.drvPath;
        "clean check is constant across different toolConfigs lists" =
          cleanCheck.drvPath == cleanOtherPaths.checks.${system}.workspace-tool-configs.drvPath;
        "forbidden check evaluates without throwing" = (builtins.tryEval forbiddenCheck.drvPath).success;
      };
    in
    {
      checks.test-tool-configs = pkgs.runCommand "test-tool-configs" { } ''
        test -e ${assertions}
        test -e ${cleanCheck}
        log=${failure}/testBuildFailure.log
        cat "$log"
        test "$(grep -cF '  - a.conf' "$log")" -eq 1
        test "$(grep -cF '  - nested/b.conf' "$log")" -eq 1
        ! grep -F 'missing.conf' "$log"
        ! grep -F 'other.conf' "$log"
        grep -iF 'inline comment' "$log"
        touch $out
      '';
    };
}
