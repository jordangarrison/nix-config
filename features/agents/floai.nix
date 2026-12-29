# FloSports' `flo` CLI and its skills.
{ inputs, ... }: {
  features.floai.home = { lib, pkgs, ... }: {
    home.packages = [ inputs.floai.packages.${pkgs.stdenv.hostPlatform.system}.flo-cli ];

    programs.agent-skills.external = lib.genAttrs [
      "flo-brand-naming"
      "git-update-pr-description"
      "setup-pitch-ci"
      "using-flo-cli"
      "using-flo-pitch"
    ] (name: "${inputs.floai}/catalog/skills/${name}");
  };
}
