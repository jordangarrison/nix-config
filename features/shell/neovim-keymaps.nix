{
  # Doom Emacs muscle memory
  features.shell.home.programs.nvf.settings.vim.keymaps = [
    # SPC SPC / SPC . / SPC , / SPC / — Doom's top-level verbs
    {
      key = "<leader><leader>";
      mode = "n";
      action = "<cmd>Telescope find_files<cr>";
      desc = "Find file in project";
    }
    {
      key = "<leader>.";
      mode = "n";
      action = "<cmd>Telescope find_files<cr>";
      desc = "Find file";
    }
    {
      key = "<leader>,";
      mode = "n";
      action = "<cmd>Telescope buffers<cr>";
      desc = "Switch buffer";
    }
    {
      key = "<leader>/";
      mode = "n";
      action = "<cmd>Telescope live_grep<cr>";
      desc = "Search project";
    }
    {
      key = "<leader>:";
      mode = "n";
      action = "<cmd>Telescope commands<cr>";
      desc = "M-x";
    }

    # file
    {
      key = "<leader>fs";
      mode = "n";
      action = "<cmd>w<cr>";
      desc = "Save file";
    }
    {
      key = "<leader>fr";
      mode = "n";
      action = "<cmd>Telescope oldfiles<cr>";
      desc = "Recent files";
    }
    {
      key = "<leader>fp";
      mode = "n";
      action = "<cmd>Telescope find_files cwd=~/dev/jordangarrison/nix-config<cr>";
      desc = "Find file in nix config";
    }

    # buffer
    {
      key = "<leader>bk";
      mode = "n";
      action = "<cmd>bd<cr>";
      desc = "Kill buffer";
    }
    {
      key = "]b";
      mode = "n";
      action = "<cmd>BufferLineCycleNext<cr>";
      desc = "Next buffer";
    }
    {
      key = "[b";
      mode = "n";
      action = "<cmd>BufferLineCyclePrev<cr>";
      desc = "Previous buffer";
    }

    # search
    {
      key = "<leader>ss";
      mode = "n";
      action = "<cmd>Telescope current_buffer_fuzzy_find<cr>";
      desc = "Search buffer";
    }

    # code
    {
      key = "<leader>cd";
      mode = "n";
      action = "<cmd>lua vim.lsp.buf.definition()<cr>";
      desc = "Jump to definition";
    }
    {
      key = "<leader>cD";
      mode = "n";
      action = "<cmd>lua vim.lsp.buf.references()<cr>";
      desc = "Jump to references";
    }
    {
      key = "<leader>cx";
      mode = "n";
      action = "<cmd>Trouble diagnostics toggle<cr>";
      desc = "List errors";
    }

    # help
    {
      key = "<leader>hk";
      mode = "n";
      action = "<cmd>Telescope keymaps<cr>";
      desc = "Search keymaps";
    }

    # open
    {
      key = "<leader>op";
      mode = "n";
      action = "<cmd>Neotree toggle<cr>";
      desc = "Project sidebar";
    }
    {
      key = "<leader>ot";
      mode = "n";
      action = "<cmd>ToggleTerm<cr>";
      desc = "Terminal";
    }

    # window: SPC w behaves as C-w, so all evil window commands carry over
    {
      key = "<leader>w";
      mode = "n";
      action = "<C-w>";
      desc = "window";
    }

    # quit
    {
      key = "<leader>qq";
      mode = "n";
      action = "<cmd>qa<cr>";
      desc = "Quit Neovim";
    }

    # toggle
    {
      key = "<leader>tl";
      mode = "n";
      action = "<cmd>set nu!<cr>";
      desc = "Toggle line numbers";
    }
    {
      key = "<leader>tw";
      mode = "n";
      action = "<cmd>set wrap!<cr>";
      desc = "Toggle word wrap";
    }

    # jag personal prefix, mirrors SPC j in Doom
    {
      key = "<leader>j/";
      mode = "n";
      action = "gcc";
      noremap = false;
      desc = "Comment line";
    }
    {
      key = "<leader>j/";
      mode = "v";
      action = "gc";
      noremap = false;
      desc = "Comment region";
    }
    {
      key = "<leader>jt";
      mode = "n";
      action = "<cmd>lua vim.o.background = vim.o.background == 'dark' and 'light' or 'dark'<cr>";
      desc = "Toggle theme";
    }
    {
      key = "<leader>js";
      mode = "n";
      action = ":!";
      silent = false;
      desc = "Shell command";
    }
    {
      key = "<leader>jc";
      mode = "n";
      action = "<cmd>TermExec direction=vertical size=80 cmd=claude<cr>";
      desc = "Claude Code";
    }
    {
      key = "<leader>jnb";
      mode = "n";
      action = "<cmd>TermExec cmd='nh os build . --no-nom'<cr>";
      desc = "nh os build .";
    }
    {
      key = "<leader>jnt";
      mode = "n";
      action = "<cmd>TermExec cmd='nh os test . --no-nom'<cr>";
      desc = "nh os test .";
    }
    {
      key = "<leader>jns";
      mode = "n";
      action = "<cmd>TermExec cmd='nh os switch . --no-nom'<cr>";
      desc = "nh os switch .";
    }
  ];
}
