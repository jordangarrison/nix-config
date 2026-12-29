# Cross-agent skills fan-out.
#
# Every skill is linked into:
#   ~/.agents/skills/<name>        — read natively by codex, pi, and opencode
#   ~/.claude/skills/<name>        — Claude Code only reads its own directory
#   ~/.gemini/config/skills/<name> — Google Antigravity (agy, app, IDE)
#   ~/.freehand/skills/<name>      — only with the freehand feature
#
# Two kinds of skill, kept apart because they change differently:
#
#  - Repo-owned skills live in users/jordangarrison/skills and are linked
#    out-of-store into the live checkout, so edits are live without a rebuild.
#    Adding one: create <name>/SKILL.md there, `git add` it (flake eval only
#    sees tracked files), and rebuild once to plant the symlinks.
#  - Upstream skills are declared in `external` as store paths: a flake input
#    subdirectory, or a path from the Nix package of the CLI the skill
#    documents, so skill and CLI versions move together. They update with the
#    flake inputs or packages they come from.
#
# Never install skills imperatively (`npx skills`, `pup skills install`,
# `readwise skills install`, `flo skills add`, hand copies). If one takes a
# declared name, the next switch on a NixOS/darwin host moves it aside to
# `<name>.backup` (home-manager.backupFileExtension), and agents then load
# that stale copy as a duplicate skill. A conflicting symlink, or any
# conflict under standalone Home Manager without `-b`, fails the switch.
{
  features.agents.home = { config, lib, pkgs, ... }:
  let
    cfg = config.programs.agent-skills;
    live = config.lib.file.mkOutOfStoreSymlink;
    liveDir = "${config.home.homeDirectory}/dev/jordangarrison/nix-config/users/jordangarrison/skills";

    repoNames = lib.attrNames (
      lib.filterAttrs (_: type: type == "directory") (builtins.readDir ../../users/jordangarrison/skills)
    );

    collisions = lib.filter (name: lib.elem name repoNames) (lib.attrNames cfg.external);

    # Checks every external skill at build time, not eval time: builtins.pathExists
    # on a package source would force it to be fetched during evaluation.
    # Copies (not links) each skill so the closure holds only the skill
    # directories, not the whole source trees and packages they come from.
    externalBundle = pkgs.runCommand "agent-skills-external" { } ''
      mkdir $out
      ${lib.concatStrings (
        lib.mapAttrsToList (name: src: ''
          if [ ! -f ${lib.escapeShellArg "${src}"}/SKILL.md ]; then
            echo "agent-skills: ${name}: no SKILL.md in ${src}" >&2
            exit 1
          fi
          cp -rL --no-preserve=mode ${lib.escapeShellArg "${src}"} $out/${lib.escapeShellArg name}
        '') cfg.external
      )}
    '';

    mkLinks = name: source: lib.listToAttrs (
      map (dir: lib.nameValuePair "${dir}/${name}" { inherit source; }) cfg.directories
    );
  in
  {
    options.programs.agent-skills = {
      directories = lib.mkOption {
        type = lib.types.listOf lib.types.str;
        description = "Directories below the home directory that get a link to every skill.";
      };

      external = lib.mkOption {
        type = lib.types.attrsOf lib.types.path;
        default = { };
        example = lib.literalExpression ''
          { gh-stack = "''${pkgs.gh-stack.src}/skills/gh-stack"; }
        '';
        description = ''
          Upstream skills: skill name to a store directory containing SKILL.md.
          Names must not collide with repo-owned skills in
          users/jordangarrison/skills.
        '';
      };

      bundle = lib.mkOption {
        type = lib.types.package;
        readOnly = true;
        description = ''
          The built bundle of external skills. Exposed so CI can build it:
          evaluation alone never runs the SKILL.md check.
        '';
      };
    };

    config = {
      programs.agent-skills = {
        bundle = externalBundle;
        directories = [ ".agents/skills" ".claude/skills" ".gemini/config/skills" ];
      };

      assertions = [
        {
          assertion = collisions == [ ];
          message = "programs.agent-skills: external skills collide with repo-owned skills: ${lib.concatStringsSep ", " collisions}";
        }
      ];

      home.file = lib.mkMerge (
        map (name: mkLinks name (live "${liveDir}/${name}")) repoNames
        ++ lib.mapAttrsToList (name: _: mkLinks name "${externalBundle}/${name}") cfg.external
      );
    };
  };
}
