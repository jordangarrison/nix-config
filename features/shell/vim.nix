{
  features.shell.home = { pkgs, ... }: {
    programs.vim = {
      enable = true;
      plugins = with pkgs.vimPlugins; [ vim-airline ];
      settings.ignorecase = true;
      extraConfig = ''
        set mouse=a
      '';
    };

    home.shellAliases.view = "vim -R";
  };
}
