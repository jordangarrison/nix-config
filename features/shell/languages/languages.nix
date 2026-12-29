{
  # Runtimes, build tools, and language servers. Doom, Helix, and Neovim use
  # the language servers from here.
  features.shell.home = { pkgs, ... }: {
    home.packages = with pkgs; [
      # Build tools
      asdf-vm
      cmake
      gcc
      gnumake
      libtool

      # Go
      go
      gopls
      godef

      # JavaScript and TypeScript
      bun
      nodejs
      yarn
      prettier
      typescript
      typescript-language-server

      # Python
      python313
      python313Packages.ipython
      uv

      # Rust
      cargo
      rust-analyzer

      lua
      ruby # try init calls the unwrapped Ruby script from its shell function

      bash-language-server
      vim-language-server
      yaml-language-server
    ];

    # Cobra CLI
    home.file.".cobra.yaml".text = ''
      author: Jordan Garrison <dev@jordangarrison.dev>
      license: MIkT
      useViper: true
    '';
  };

  features.shell.homeLinux = { pkgs, ... }: {
    home.packages = [ pkgs.deno pkgs.glibc ];
  };
}
