{
  features.freehand.home = { config, pkgs, ... }: {
    home.packages = [ (pkgs.callPackage ../../packages/freehand { }) ];

    # FreeHand writes trust decisions to config.json. Keep that file mutable.
    home.file.".freehand/AGENTS.md".source =
      config.lib.file.mkOutOfStoreSymlink "${config.agentsLive}/AGENTS.md";

    programs.agent-skills.directories = [ ".freehand/skills" ];
  };
}
