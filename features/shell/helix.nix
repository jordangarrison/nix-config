{
  features.shell.home = { pkgs, ... }: {
    programs.helix = {
      enable = true;
      extraPackages = with pkgs; [
        gopls
        gotools # goimports
        typescript-language-server
        rust-analyzer
        elixir-ls
        nil # nix LSP
        nixfmt
        marksman # markdown
      ];
      settings = {
        theme = "noctalia";
        editor = {
          cursor-shape = {
            normal = "block";
            insert = "bar";
            select = "underline";
          };
          file-picker.hidden = false;
          indent-guides.render = true;
          line-number = "relative";
          lsp.display-messages = true;
        };
      };
      languages.language = [
        {
          name = "nix";
          auto-format = true;
          formatter.command = "nixfmt";
        }
        {
          name = "go";
          auto-format = true; # Runs goimports + gofmt on save via gopls
        }
        {
          name = "typescript";
          auto-format = true; # Format on save via typescript-language-server
        }
        {
          name = "rust";
          auto-format = true; # Runs rustfmt on save via rust-analyzer
        }
        {
          name = "elixir";
          auto-format = true; # Runs mix format on save via elixir-ls
        }
      ];
    };
  };
}
