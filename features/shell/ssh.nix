{
  features.shell.home = { pkgs, ... }: {
    home.packages = [ pkgs.gnupg ];

    # Not programs.ssh: ssh rejects the permissions of its symlink. Copy the
    # file on change instead.
    home.file.".ssh/config_source" = {
      source = ../../users/jordangarrison/configs/ssh/config;
      onChange = "cat ~/.ssh/config_source > ~/.ssh/config && chmod 600 ~/.ssh/config";
    };

    home.shellAliases.sshconfig = "$EDITOR ~/.ssh/config";
  };

  features.shell.homeLinux = { pkgs, ... }: {
    programs.gpg.enable = true;
    home.packages = [ pkgs.pinentry-gnome3 ];
  };
}
