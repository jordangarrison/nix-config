# Moving between directories, and what loads when you enter one.
{ inputs, ... }: {
  features.shell.home = {
    imports = [ inputs.try.homeModules.default ];

    programs.zoxide = {
      enable = true;
      enableZshIntegration = true;
      # options = [ "--cmd cd" ];
    };

    # Throwaway experiment directories. zsh.nix has the completion.
    programs.try = {
      enable = true;
      path = "~/dev/tries";
    };

    programs.direnv = {
      enable = true;
      nix-direnv.enable = true;
    };
  };
}
