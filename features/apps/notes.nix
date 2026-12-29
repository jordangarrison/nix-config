{
  # Notes, tasks, and file sync.
  features.notes = {
    nixos = { pkgs, ... }: {
      users.users.jordangarrison.packages = [
        pkgs.obsidian
        pkgs.todoist-electron
        pkgs.stable.nextcloud-client
      ];
    };
    home = { pkgs, ... }: {
      home.packages = [ pkgs.todoist ]; # CLI
    };
  };
}
