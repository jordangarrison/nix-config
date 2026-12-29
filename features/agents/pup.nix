# Datadog's CLI and the skills that come with it.
{
  features.pup.home = { lib, pkgs, ... }:
  let
    # pup embeds its skills in the binary. The platform argument is
    # required but only picks a target directory, which --dir overrides;
    # the SKILL.md files are identical for every platform.
    pupSkills = pkgs.runCommand "pup-skills-${pkgs.pup.version}" {
      nativeBuildInputs = [ pkgs.pup ];
    } ''
      export HOME=$TMPDIR
      pup skills install codex --type=skill --dir $out --no-agent
    '';
  in
  {
    home.packages = [ pkgs.pup ]; # AI-agent-ready CLI for Datadog's observability platform

    programs.agent-skills.external = lib.genAttrs [
      "dd-apm"
      "dd-code-generation"
      "dd-debugger"
      "dd-docs"
      "dd-file-issue"
      "dd-logs"
      "dd-monitors"
      "dd-pup"
      "dd-symdb"
      "dd-triage-flaky-test"
      "dd-unblock-pr"
    ] (name: "${pupSkills}/${name}");
  };
}
