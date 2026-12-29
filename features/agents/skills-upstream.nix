# Upstream skills for every machine. A skill for a CLI comes from that CLI's
# package, so it is version-locked to it, and a CLI that only some machines
# have brings its own skill (herdr.nix, pup.nix, floai.nix). The rest come from
# `flake = false` inputs. See docs/plans/2026-09-23-declarative-agent-skills.md.
{ inputs, ... }: {
  features.agents.home = { lib, pkgs, ... }:
  let
    fromDir = dir: names: lib.genAttrs names (name: "${dir}/${name}");
    # Manual workflows cannot invoke hidden skills through the Skill tool.
    # Read their installed references directly, including in delegated tasks.
    manualReferences = {
      implement-spec = "tdd";
      improve-codebase-architecture = "codebase-design";
      retro = "writing-for-agents";
      tdd = "codebase-design";
    };
    # Keep explicit skill commands, but omit these descriptions from
    # automatic discovery in agents that honor disable-model-invocation.
    manualFromDir =
      dir: names:
      lib.genAttrs names (
        name:
        pkgs.runCommand "manual-skill-${name}" { } ''
          cp -rL --no-preserve=mode ${dir}/${name} "$out"
          cd "$out"
          test "$(head -n1 SKILL.md)" = '---'
          sed -i '1,/^---$/ {
            /^disable-model-invocation:/d
            1a disable-model-invocation: true
          }' SKILL.md
          ${lib.optionalString (builtins.hasAttr name manualReferences) (
            let
              ref = manualReferences.${name};
              path = "~/.agents/skills/${ref}/SKILL.md";
            in
            ''
              sed -Ei 's|[Cc]all(s?) the Skill tool with ["`]${ref}["`]|read\1 `${path}`|g' SKILL.md
              grep -Fq '${path}' SKILL.md
            ''
          )}
        ''
      );
  in
  {
    programs.agent-skills.external = lib.mkMerge [
      (fromDir "${pkgs.gws.src}/skills" [
        "gws-shared"
        "gws-gmail"
        "gws-gmail-read"
        "gws-gmail-reply"
        "gws-gmail-reply-all"
        "gws-gmail-send"
        "gws-gmail-triage"
        "gws-drive"
        "gws-drive-upload"
        "gws-docs"
        "gws-docs-write"
        "gws-sheets"
        "gws-sheets-read"
        "gws-calendar"
        "gws-calendar-agenda"
        "gws-people"
      ])
      (fromDir "${pkgs.master.gh-stack.src}/skills" [ "gh-stack" ])
      (fromDir "${inputs.aws-use-sso}/skills" [ "aws-use-sso" ])
      (fromDir "${inputs.anthropic-skills}/skills" [ "frontend-design" ])
      (manualFromDir "${inputs.archify}" [ "archify" ])
      (fromDir "${inputs.ash-kindle}/skills" [ "ash-kindle" ])
      (fromDir "${inputs.boristane-agent-skills}/skills" [ "logging-best-practices" ])
      (fromDir "${inputs.caveman}/skills" [ "caveman" ])
      (fromDir "${inputs.diagram-design}/skills" [ "diagram-design" ])
      # code-review and diagnosing-bugs are local. Keep the three upstream
      # callers manual, with direct references to their hidden dependencies.
      (manualFromDir "${inputs.mattpocock-skills}/skills/engineering" [
        "codebase-design"
        "implement-spec"
        "improve-codebase-architecture"
        "retro"
        "tdd"
      ])
      (fromDir "${inputs.mattpocock-skills}/skills/engineering" [
        "domain-modeling"
        "grill-with-docs"
        "pr"
        "setup-matt-pocock-skills"
        "to-spec"
        "to-tickets"
        "wayfinder"
        "wizard"
      ])
      (fromDir "${inputs.mattpocock-skills}/skills/productivity" [
        "grill-me"
        "grilling"
        "handoff"
        "to-questionnaire"
        "wait-what"
      ])
      (manualFromDir "${inputs.mattpocock-skills}/skills/productivity" [ "writing-for-agents" ])
      (manualFromDir "${inputs.readwise-skills}/skills" [
        "book-review"
        "build-persona"
        "feed-catchup"
        "highlight-graph"
        "now-reading-page"
        "quiz"
        "reader-recap"
        "readwise-cli"
        "surprise-me"
        "triage"
      ])
    ];
  };
}
