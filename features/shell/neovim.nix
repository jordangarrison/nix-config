# Neovim through nvf. Doom-style: the leader keys match Doom Emacs where they
# can. More keys are in neovim-keymaps.nix.
{ inputs, ... }: {
  features.shell.home = {
    imports = [ inputs.nvf.homeModules.default ];

    # Most settings are documented in the nvf appendix.
    programs.nvf = {
      enable = true;
      settings.vim = {
        # Suppress lspconfig deprecation warning until nvf migrates to vim.lsp.config
        # See: https://github.com/NotAShelf/nvf/issues/1225
        luaConfigPre = ''
          local notify = vim.notify
          vim.notify = function(msg, ...)
            if msg:match("The `require%(.*lspconfig.*)` \"framework\" is deprecated") then
              return
            end
            notify(msg, ...)
          end
        '';
        assistant = {
          copilot.enable = true;
        };
        autocomplete = {
          # corfu equivalent: as-you-type completion popup
          blink-cmp.enable = true;
        };
        binds = {
          whichKey = {
            enable = true;
            # Doom-style prefix labels
            register = {
              "<leader>b" = "buffer";
              "<leader>c" = "code";
              "<leader>f" = "file";
              "<leader>g" = "git";
              "<leader>h" = "help";
              "<leader>j" = "jag";
              "<leader>jn" = "nix";
              "<leader>o" = "open";
              "<leader>p" = "project";
              "<leader>q" = "quit";
              "<leader>s" = "search";
              "<leader>t" = "toggle";
              "<leader>w" = "window";
            };
          };
          cheatsheet.enable = true;
        };
        comments.comment-nvim.enable = true; # gc/gcc, like evil-commentary
        dashboard.dashboard-nvim.enable = true; # doom-dashboard equivalent
        filetree.neo-tree.enable = true; # treemacs equivalent
        git = {
          enable = true;
          gitsigns.enable = true;
          gitsigns.codeActions.enable = false;
        };
        languages = {
          enableTreesitter = true;
          enableExtraDiagnostics = true;
          bash.enable = true;
          go = {
            enable = true;
            lsp.enable = true;
          };
          html.enable = true;
          markdown.enable = true;
          nix.enable = true;
          python.enable = true;
          svelte.enable = true;
          typescript.enable = true;
        };
        lsp = {
          enable = true;
          formatOnSave = true;
          lightbulb.enable = true;
          trouble.enable = true;
          presets.tailwindcss-language-server.enable = true;
          # Doom lookup/code bindings
          mappings = {
            goToDefinition = "gd";
            listReferences = "gD";
            listImplementations = "gI";
            hover = "K";
            codeAction = "<leader>ca";
            renameSymbol = "<leader>cr";
            format = "<leader>cf";
            goToType = "<leader>ct";
            nextDiagnostic = "]e";
            previousDiagnostic = "[e";
          };
        };
        notes.todo-comments.enable = true; # hl-todo equivalent
        projects.project-nvim.enable = true; # projectile equivalent
        statusline.lualine = {
          enable = true;
          setupOpts.options.theme = "auto";
        };
        tabline.nvimBufferline = {
          enable = true; # doom tabs module
          mappings = {
            closeCurrent = "<leader>bd";
            cycleNext = "<leader>bn";
            cyclePrevious = "<leader>bp";
          };
        };
        telescope = {
          enable = true;
          mappings = {
            findFiles = "<leader>ff";
            buffers = "<leader>bb";
            liveGrep = "<leader>sp";
            helpTags = "<leader>hh";
            findProjects = "<leader>pp";
            resume = "<leader>'";
            treesitter = "<leader>si";
          };
        };
        terminal = {
          toggleterm = {
            enable = true;
            lazygit.enable = true; # magit stand-in on <leader>gg
          };
        };
        theme = {
          enable = true;
          default = "rose-pine";
          themes.rose-pine = {
            enable = true;
            setupOpts = { style = "main"; transparent = true; };
          };
        };
        visuals = {
          indent-blankline.enable = true; # doom indent-guides
          nvim-web-devicons.enable = true;
        };
        viAlias = true;
        vimAlias = true;
      };
    };

    home.shellAliases.n = "nvim";
  };
}
