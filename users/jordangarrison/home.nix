{
  config,
  pkgs,
  lib,
  username,
  homeDirectory,
  inputs,
  userApps ? { },
  ...
}:

let
  borkedNsScriptPath = pkgs.writeTextFile {
    name = "borked-ns";
    text = builtins.readFile ./tools/scripts/borked-ns.sh;
  };
  binauralBeatsScriptPath = pkgs.writeTextFile {
    name = "binarual-beats";
    text = builtins.readFile ./tools/scripts/binaural-beats.sh;
  };
  # Use pgtk variant on Linux for native Wayland support
  emacsPackage = if pkgs.stdenv.hostPlatform.isLinux then pkgs.emacs-pgtk else pkgs.emacs;
in
{
  imports = [
    inputs.try.homeModules.default
    ./tools/nvim/nvf.nix
    ../../modules/home/languages
    ../../modules/home/tuicr
  ];

  languages = {
    clojure.enable = true;
    elixir.enable = true;
    erlang.enable = true;
    gleam.enable = true;
  };

  # Nix settings (required for standalone Home Manager on non-NixOS systems)
  # Use mkDefault so NixOS Home Manager module can override with system's nix package
  nix.package = lib.mkDefault pkgs.nix;
  nix.settings.experimental-features = [
    "nix-command"
    "flakes"
  ];

  # This value determines the Home Manager release that your
  # configuration is compatible with. This helps avoid breakage
  # when a new Home Manager release introduces backwards
  # incompatible changes.
  #
  # You can update Home Manager without changing this value. See
  # the Home Manager release notes for a list of state version
  # changes in each release.
  home.stateVersion = "21.11";

  # PATH management
  home.sessionPath = [
    "$HOME/.local/bin"
    "$HOME/.emacs.d/bin"
    "$HOME/.cargo/bin"
  ]
  ++ lib.optionals pkgs.stdenv.hostPlatform.isDarwin [ "/opt/homebrew/bin" ];

  # Environment variables
  home.sessionVariables = {
    DEV_PATH = "$HOME/dev";
    EDITOR = "nvim";
  };

  # Let Home Manager install and manage itself.
  programs.home-manager.enable = true;

  home.packages =
    with pkgs;
    [
      # nix utilities
      devenv
      nh
      devbox

      otel-tui # Terminal OpenTelemetry viewer
      stack-cli # Squash-safe stacked PR/MR repair CLI (kitlangton/stack), installs `stack`

      # Script packages (wrapped with dependencies)
      cloudflare-zero-wire-changes # New or changed Cloudflare Radar Zero Wire briefings
      myip # Public IP with geolocation
      gi # gitignore template fetcher
      tmux-cht # Cheat sheet lookup in tmux
      ksn # kubectl namespace switcher
      claude-switch # Claude Code credential profile switcher

      td
      readwise-cli # Readwise & Reader CLI
      varlock # AI-safe .env files: schemas for agents, secrets for humans

      # Apps
      arandr
      cliamp # Winamp-style terminal music player
      wezterm
      # doom-emacs

      # Tree-sitter grammars for Emacs
      emacsPackages.treesit-grammars.with-all-grammars

      # Utilities
      # aider-chat  # Temporarily disabled due to texlive build issue
      btop
      exercism
      jira-cli-go
      k9s
      nil
      tenv
      terraform-ls
      amazon-ecr-credential-helper
      asdf-vm
      awscli2
      bat
      cachix
      cargo
      cmake
      diff-so-fancy
      fd
      flarectl-wrapped
      github-copilot-cli
      gnumake
      gnutls
      jq
      kubectl
      kubernetes-helm-wrapped
      kustomize
      libheif
      libtool
      # mosh
      nixpacks
      nmap
      pandoc
      ripgrep
      sqlite
      # terraform-docs # temporarily disabled due to build failure
      tree
      up

      # Fonts
      source-code-pro
      fira-code

      # Git
      ghq
      git
      git-crypt
      gnupg

      # Language Servers and runtimes
      bun
      gcc
      go
      gopls
      godef
      lua
      nixpkgs-fmt
      nodejs
      ruby # try init calls the unwrapped Ruby script from its shell function
      bash-language-server
      prettier
      typescript
      typescript-language-server
      vim-language-server
      yaml-language-server
      yarn

      #python
      python313
      python313Packages.ipython
      uv

      rust-analyzer

      # Get lazy
      lazycli
      lazydocker
      lazygit
      lazyjournal
      lazysql

      # Code review TUI
      inputs.tuicr.packages.${pkgs.stdenv.hostPlatform.system}.default

      # AWS Tools from flake inputs
      inputs.aws-tools.packages.${pkgs.stdenv.hostPlatform.system}.default
      inputs.aws-use-sso.packages.${pkgs.stdenv.hostPlatform.system}.default

      # Google Workspace CLI
      gws
    ]
    ++ lib.optionals (userApps.google-cloud-sdk.enable or false) [
      (stable.google-cloud-sdk.withExtraComponents [
        stable.google-cloud-sdk.components.gke-gcloud-auth-plugin
      ])
    ]
    ++ lib.optionals (userApps.azure-cli.enable or false) [
      azure-cli
    ]
    ++ lib.optionals (userApps.okta.enable or false) [
      okta-cli-client
    ]
    ++ lib.optionals (userApps.pup.enable or false) [
      pup # AI-agent-ready CLI for Datadog's observability platform
    ]
    ++ lib.optionals (userApps.namespace.enable or false) [
      namespace-cli # nsc/ns CLIs for Namespace (namespace.so)
    ]
    ++ lib.optionals (userApps.floai.enable or false) [
      inputs.floai.packages.${pkgs.stdenv.hostPlatform.system}.flo-cli
    ]
    ++ lib.optionals (userApps.handy.enable or false) (
      [ llm-agents.handy ]
      # Handy needs a native Wayland typing tool; its Enigo/X11 fallback
      # cannot reliably type into Niri clients and can also prevent copying.
      ++ lib.optionals pkgs.stdenv.hostPlatform.isLinux [ wtype ]
    )
    ++ lib.optionals (userApps.trilium.enable or false) [
      trilium-desktop
    ]
    ++ lib.optionals (userApps.todoist.enable or false) [
      todoist
    ]
    ++ (
      if pkgs.stdenv.hostPlatform.isDarwin then
        [
          glibtool
        ]
      else
        [
          aws-sso-cli
          bibletime
          comixcursors
          deno
          dig
          # emacs
          emacsPackages.sqlite3
          glibc
          pavucontrol
          pinentry-gnome3
          remmina
          signal-cli # Signal CLI; Linux only, account linking is per host
          vial
          wally-cli
          xcb-util-cursor
          xclip

          # Flake input packages
          inputs.hubctl.packages.${pkgs.stdenv.hostPlatform.system}.default
          ghostty
        ]
    )
    ++ lib.optionals ((userApps.discord.enable or false) && pkgs.stdenv.hostPlatform.isLinux) [
      discord
    ]
    ++ lib.optionals ((userApps.signal.enable or false) && pkgs.stdenv.hostPlatform.isLinux) [
      (pkgs.symlinkJoin {
        name = "signal-desktop";
        paths = [ pkgs.signal-desktop ];
        buildInputs = [ pkgs.makeWrapper ];
        postBuild = ''
          wrapProgram $out/bin/signal-desktop \
            --add-flags "--password-store=gnome-libsecret"
        '';
      })
    ]
    ++ lib.optionals ((userApps.obs.enable or false) && pkgs.stdenv.hostPlatform.isLinux) [
      obs-studio
    ]
    ++ lib.optionals (userApps.spotify.enable or false) [
      spotify
    ]
    ++ lib.optionals (userApps.slack.enable or false) [
      stable.slack
    ]
    ++ lib.optionals (userApps.freelens.enable or false) [
      freelens-bin
    ];

  programs.try = {
    enable = true;
    path = "~/dev/tries";
  };

  programs.gpg = {
    enable = pkgs.stdenv.hostPlatform.isLinux;
  };

  # services.gpg-agent = { enable = pkgs.stdenv.hostPlatform.isLinux; };

  programs.zsh = {
    enable = true;
    oh-my-zsh = {
      enable = true;
      plugins = [ "git" ];
      theme = "";
    };
    autosuggestion.enable = true;
    syntaxHighlighting.enable = true;
    enableCompletion = true;
    initContent = ''
      # Dumb terminal handling (Emacs TRAMP)
      if [[ $TERM = dumb ]]; then
        unset zle_bracketed_paste
        return
      fi

      # VSCode shell integration (disabled — vscode removed)
      # [[ "$TERM_PROGRAM" == "vscode" ]] && . "$(code --locate-shell-integration-path zsh)"

      # Nix daemon (Darwin only)
      if [[ "$(uname -s)" == "Darwin" ]] && [ -e '/nix/var/nix/profiles/default/etc/profile.d/nix-daemon.sh' ]; then
        . '/nix/var/nix/profiles/default/etc/profile.d/nix-daemon.sh'
      fi

      alias fd="fd --color=never"

      # try has no upstream completion script; offer commands and existing tries.
      _try_completion() {
        local dir
        local -a commands tries
        commands=(
          'clone:Clone a Git repository'
          'worktree:Create a Git worktree'
          '.:Create a worktree from the current directory'
          '--help:Show help'
        )
        if (( CURRENT == 2 )); then
          for dir in "$HOME${lib.removePrefix "~" config.programs.try.path}"/*(N/); do
            tries+=( "''${dir:t}" )
          done
          _describe -t commands 'try command' commands
          _describe -t tries 'experiment' tries
        elif [[ ''${words[2]} == worktree ]]; then
          _files -/
        fi
      }
      compdef _try_completion try

      # Load user secrets if present
      [ -f "$HOME/.env" ] && source "$HOME/.env"

      # source ''${vscodeScriptPath}  # disabled — vscode wrapper removed
      source ${borkedNsScriptPath}
    '';
  };

  programs.zoxide = {
    enable = true;
    enableZshIntegration = true;
    # options = [ "--cmd cd" ];
  };

  programs.atuin = {
    enable = true;
    enableZshIntegration = true;
    # The Herdr app's atuin-threads mod needs `atuin threads` (18.24.3+).
    # nixpkgs has 18.23.0. Remove this override when nixpkgs ships 18.24.3+.
    package = pkgs.master.atuin.overrideAttrs (
      finalAttrs: old: {
        version = "18.24.4";
        src = pkgs.fetchFromGitHub {
          owner = "atuinsh";
          repo = "atuin";
          tag = "v${finalAttrs.version}";
          hash = "sha256-IyAR7TZqMrCuflkfs9Rgnfm5PrUDYVi0O8//WU8/KAI=";
        };
        cargoDeps = pkgs.rustPlatform.fetchCargoVendor {
          inherit (finalAttrs) src;
          hash = "sha256-rwB3hdVygTRAxaSCIioFAjMWw9V5bkRUBXHyFrQ4MtI=";
        };
        # 18.24's atuin-server tests need Postgres and a live server, absent
        # in the sandbox. This package does not build the server.
        cargoTestFlags = [
          "--workspace"
          "--exclude"
          "atuin-server"
        ];
        # Tests that depend on the macOS build machine, not on atuin:
        # - The resume tests look for a running pi in the process list. The
        #   macOS sandbox shows every process on the machine, so a pi
        #   session open during the build fails them.
        # - The reload test needs the reload to be slow enough to time;
        #   on Apple silicon it is not ("reload too fast to measure").
        checkFlags =
          (old.checkFlags or [ ])
          ++ lib.optionals pkgs.stdenv.hostPlatform.isDarwin [
            "--skip=a_copy_behind_another_machine_catches_up_as_it_resumes"
            "--skip=a_diverged_copy_resumes_only_as_chosen"
            "--skip=a_session_gone_on_with_elsewhere_catches_up_where_it_came_from"
            "--skip=end_history_is_not_starved_by_an_index_reload"
          ];
      }
    );
    # Threads capture needs the daemon. This is what
    # `atuin config enable threads` writes, done declaratively.
    daemon.enable = true;
    settings = {
      sync_frequency = "10m";
      inline_height = 20;
      threads.capture = true;
    };
  };

  programs.gh = {
    enable = true;
    settings = {
      git_protocol = "ssh";
    };
    extensions = with pkgs; [
      gh-dash
      master.gh-stack
    ];
  };

  programs.git = {
    enable = true;
    lfs.enable = true;
    signing.format = "openpgp";
    settings = {
      user = {
        name = "Jordan Garrison";
        email = "jordangarrison@users.noreply.github.com";
      };
      init.defaultBranch = "main";
      pull.ff = "only";
      merge.tool = "vimdiff";
      core.editor = "nvim";
      url."git@github.com:".insteadOf = "https://github.com/";
      github.user = "jordangarrison";
      gitlab.user = "jordan.andrew.garrison";
      alias = {
        co = "checkout";
        cob = "checkout -b";
        f = "fetch -p";
        c = "commit -m";
        p = "pull";
        pu = "!git push -u origin $(git rev-parse --abbrev-ref HEAD)";
        ba = "branch -a";
        bd = "branch -d";
        bD = "branch -D";
        dc = "diff --cached";
        dh = "diff ORIG_HEAD HEAD";
        dp = "diff HEAD^ HEAD";
        dop = "diff ORIG_HEAD^ ORIG_HEAD";
        st = "status -sb";
        a = "add -p";
        aa = "add --all";
        plog = "log --graph --pretty='format:%C(red)%d%C(reset) %C(yellow)%h%C(reset) %ar %C(green)%aN%C(reset) %s'";
        lg = "log --color --graph --pretty=format:'%Cred%h%Creset -%C(yellow)%d%Creset %s %Cgreen(%cr) %C(bold blue)<%an>%Creset' --abbrev-commit";
        tlog = "log --stat --since='1 Day Ago' --graph --pretty=oneline --abbrev-commit --date=relative";
        rank = "shortlog -sn --no-merges";
        bdm = "!git branch --merged | grep -v '*' | xargs -n 1 git branch -d";
        aliases = "!git config --list | grep alias";
      };
    };
  };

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
        file-picker = {
          hidden = false;
        };
        indent-guides = {
          render = true;
        };
        line-number = "relative";
        lsp = {
          display-messages = true;
        };
      };
    };
    languages = {
      language = [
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

  programs.tmux = {
    enable = true;
  };

  programs.vim = {
    enable = true;
    plugins = with pkgs.vimPlugins; [ vim-airline ];
    settings = {
      ignorecase = true;
    };
    extraConfig = ''
      set mouse=a
    '';
  };

  programs.vscode = {
    enable = userApps.vscode.enable or false;
    # package = pkgs.code-cursor;
  };

  programs.emacs = {
    enable = true;
    # Use pgtk variant on Linux for native Wayland support (fixes blurry text with fractional scaling)
    package = emacsPackage;
  };

  # Doom caches Emacs' absolute load-path, including Nix store paths, in an
  # init file keyed only by the Emacs version. Rebuild that cache when Nix
  # changes the store path without changing the version.
  home.activation.doomSyncOnEmacsChange = lib.mkIf pkgs.stdenv.hostPlatform.isLinux (
    lib.hm.dag.entryAfter [ "writeBoundary" ] ''
      doom_cli="${homeDirectory}/.emacs.d/bin/doom"
      doom_init="${homeDirectory}/.emacs.d/.local/etc/@/init.${lib.versions.majorMinor emacsPackage.version}.el"

      if [[ -x "$doom_cli" ]] \
        && { [[ ! -f "$doom_init" ]] || ! ${pkgs.gnugrep}/bin/grep -Fq "${emacsPackage}" "$doom_init"; }
      then
        echo "Doom cache references an old Emacs store path; running doom sync -U"
        if ! run ${pkgs.coreutils}/bin/env \
          PATH="${
            lib.makeBinPath [
              config.programs.emacs.finalPackage
              pkgs.bash
              pkgs.coreutils
              pkgs.findutils
              pkgs.git
              pkgs.gnugrep
              pkgs.gnused
            ]
          }:$PATH" \
          "$doom_cli" sync -U
        then
          echo "Doom sync failed; Emacs daemon may not start" >&2
        fi
      fi
    ''
  );

  programs.direnv = {
    enable = true;
    nix-direnv = {
      enable = true;
      # enableFlakes = true;
    };
  };

  # Alacritty - lightweight terminal that works well with tiling WMs and Niri clipboard
  programs.alacritty = {
    enable = true;
    settings = {
      general.live_config_reload = true;

      window = {
        decorations = "none";
        startup_mode = "Windowed";
        opacity = 0.80;
        padding = {
          x = 5;
          y = 5;
        };
      };

      font = {
        size = 10;
        normal = {
          family = "Source Code Pro";
          style = "Semibold";
        };
        bold = {
          family = "Source Code Pro";
          style = "Bold";
        };
        offset = {
          x = 0;
          y = 5;
        };
      };

      # Claude Code terminal integration - Shift+Enter for multiline input
      keyboard.bindings = [
        {
          key = "Return";
          mods = "Shift";
          chars = "\\n";
        }
      ];

      # Noctalia color theme (rose-pine inspired)
      colors = {
        primary = {
          foreground = "#e0def4";
          background = "#1f1d2e";
          dim_foreground = "#908caa";
          bright_foreground = "#e0def4";
        };
        cursor = {
          text = "#e0def4";
          cursor = "#524f67";
        };
        vi_mode_cursor = {
          text = "#e0def4";
          cursor = "#524f67";
        };
        search = {
          matches = {
            foreground = "#908caa";
            background = "#26233a";
          };
          focused_match = {
            foreground = "#191724";
            background = "#ebbcba";
          };
        };
        hints = {
          start = {
            foreground = "#908caa";
            background = "#1f1d2e";
          };
          end = {
            foreground = "#6e6a86";
            background = "#1f1d2e";
          };
        };
        line_indicator = {
          foreground = "None";
          background = "None";
        };
        footer_bar = {
          foreground = "#e0def4";
          background = "#1f1d2e";
        };
        selection = {
          text = "#e0def4";
          background = "#403d52";
        };
        normal = {
          black = "#26233a";
          red = "#eb6f92";
          green = "#31748f";
          yellow = "#f6c177";
          blue = "#9ccfd8";
          magenta = "#c4a7e7";
          cyan = "#ebbcba";
          white = "#e0def4";
        };
        bright = {
          black = "#6e6a86";
          red = "#eb6f92";
          green = "#31748f";
          yellow = "#f6c177";
          blue = "#9ccfd8";
          magenta = "#c4a7e7";
          cyan = "#ebbcba";
          white = "#e0def4";
        };
        dim = {
          black = "#6e6a86";
          red = "#eb6f92";
          green = "#31748f";
          yellow = "#f6c177";
          blue = "#9ccfd8";
          magenta = "#c4a7e7";
          cyan = "#ebbcba";
          white = "#e0def4";
        };
      };
    };
  };

  # FZF - fuzzy finder with shell integration
  programs.fzf = {
    enable = true;
    enableZshIntegration = true;
    defaultCommand = "fd --type f";
    defaultOptions = [
      "--height 40%"
      "--border"
    ];
    fileWidget.command = "fd --type f";
    fileWidget.options = [ "--preview 'bat --style=numbers --color=always --line-range :500 {}'" ];
    changeDirWidget.command = "fd --type d";
    # Atuin already owns Ctrl-R in zsh; avoid installing a competing binding.
    historyWidget.zsh.command = "";
  };

  # Starship prompt
  programs.starship = {
    enable = true;
    enableZshIntegration = true;
    settings = {
      character = {
        success_symbol = "[➜](bold green) ";
        error_symbol = "[✗](bold red) ";
      };
      kubernetes.disabled = false;
      aws.symbol = "AWS ";
      gcloud.symbol = "GCP ";
    };
  };

  # Disable programs.ssh to avoid symlink permission issues
  # Using home.file approach with onChange instead

  home.shellAliases = {
    # Editors (use emacs-pgtk on Linux for native Wayland support)
    ec = "${emacsPackage}/bin/emacsclient -a emacs -nw";
    e = "${emacsPackage}/bin/emacsclient -a emacs -nw";
    ee = "${emacsPackage}/bin/emacsclient -a emacs -nw $(${pkgs.fd}/bin/fd --type f | ${pkgs.fzf}/bin/fzf --preview '${pkgs.bat}/bin/bat --style=numbers --color=always --line-range :500 {}')";
    eg = "${emacsPackage}/bin/emacsclient -a emacs";
    n = "nvim";
    view = "vim -R";

    # Shell/Navigation
    l = "ls -ltarh";
    ll = "ls -lh";
    la = "ls -a";
    lt = "ls -ltrh";
    dev = "cd $DEV_PATH";
    gogroot = "cd $(git rev-parse --show-toplevel)";

    # Git (OMZ git plugin provides gst, gco, gp, gl, gaa, etc.)
    c = "git commit -m";
    gss = "git status --short";
    pu = "git push -u origin $(git rev-parse --abbrev-ref HEAD)";
    p = "git pull";
    gd = "${pkgs.git}/bin/git diff --color | ${pkgs.diff-so-fancy}/bin/diff-so-fancy | less --tabs=4 -RFX";
    gdca = "${pkgs.git}/bin/git diff --color --cached | ${pkgs.diff-so-fancy}/bin/diff-so-fancy | less --tabs=4 -RFX";

    # Kubernetes
    k = "kubectl";
    kubeconfig = "$EDITOR ~/.kube/config";

    # AWS
    awsconfig = "$EDITOR ~/.aws/config";

    # Config editing
    zshconfig = "$EDITOR ~/.zshrc";
    sshconfig = "$EDITOR ~/.ssh/config";
    gitconfig = "$EDITOR ~/.gitconfig";

    # Utilities
    icanhazip = "curl -s https://api.ipify.org";
  };

  home.file = {
    # SSH config with proper permissions fix
    ".ssh/config_source" = {
      source = ./configs/ssh/config;
      onChange = "cat ~/.ssh/config_source > ~/.ssh/config && chmod 600 ~/.ssh/config";
    };

    # doom emacs (linked directly to repo, not via Nix store)
    ".doom.d/init.el".source =
      config.lib.file.mkOutOfStoreSymlink "${homeDirectory}/dev/jordangarrison/nix-config/users/jordangarrison/tools/doom.d/init.el";
    ".doom.d/packages.el".source =
      config.lib.file.mkOutOfStoreSymlink "${homeDirectory}/dev/jordangarrison/nix-config/users/jordangarrison/tools/doom.d/packages.el";
    ".doom.d/config.org".source =
      config.lib.file.mkOutOfStoreSymlink "${homeDirectory}/dev/jordangarrison/nix-config/users/jordangarrison/tools/doom.d/config.org";
    ".doom.d/themes".source =
      config.lib.file.mkOutOfStoreSymlink "${homeDirectory}/dev/jordangarrison/nix-config/users/jordangarrison/tools/doom.d/themes";
    ".emacs.d/init.el".text = ''
      (load "default.el")
    '';

    # hyprland - now managed by configs/hypr/hyprland-home.nix module
    # Individual config files are symlinked via mkOutOfStoreSymlink for live editing

    # neovim configuration now handled by nvf
    # ".config/nvim/init.lua".source = ./tools/nvim/jag.lua;

    # Cobra CLI
    ".cobra.yaml".text = ''
      author: Jordan Garrison <dev@jordangarrison.dev>
      license: MIkT
      useViper: true
    '';

    # Claude Desktop
    # "Library/Application Support/Claude/claude_desktop_config.json" =
    #   lib.mkIf pkgs.stdenv.hostPlatform.isDarwin {
    #     source = ./tools/claude-desktop/claude_desktop_config.json;
    #   };

    # Espanso
    ".config/espanso/match/base.yml" = lib.mkIf (!pkgs.stdenv.hostPlatform.isDarwin) {
      source = ./tools/espanso/match/base.yml;
    };
    "Library/Application Support/espanso/match/base.yml" = lib.mkIf pkgs.stdenv.hostPlatform.isDarwin {
      source = ./tools/espanso/match/base.yml;
    };

    # LinearMouse
    # ".config/linearmouse/linearmouse.json" = lib.mkIf pkgs.stdenv.hostPlatform.isDarwin {
    #   source = ./tools/linearmouse/linearmouse.json;
    # };

    # Wezterm (linked directly to repo, not via Nix store)
    ".config/wezterm/wezterm.lua".source =
      config.lib.file.mkOutOfStoreSymlink "${homeDirectory}/dev/jordangarrison/nix-config/users/jordangarrison/tools/wezterm/wezterm.lua";

    # tmux-cht data files (script hardcodes ~/.tmux-cht-* paths)
    ".tmux-cht-languages".source = ./tools/scripts/tmux-cht-languages.txt;
    ".tmux-cht-commands".source = ./tools/scripts/tmux-cht-commands.txt;

    # gen-dynamic-wallpaper (macOS-specific, not packaged yet)
    ".local/bin/gen-dynamic-wallpaper" = {
      source = ./tools/scripts/gen-dynamic-wallpaper.sh;
      executable = true;
    };
  };

  # Handy daemon: keep a running instance so the compositor's
  # `handy --toggle-transcription` bind hits something. Pinning ExecStart to
  # the store path means home-manager restarts the unit on package bumps.
  # Linux-only: systemd.user.services doesn't exist in home-manager on darwin.
  systemd.user.services = lib.mkIf (pkgs.stdenv.hostPlatform.isLinux && (userApps.handy.enable or false)) {
    handy = {
      Unit = {
        Description = "Handy - push-to-talk speech-to-text";
        PartOf = [ "graphical-session.target" ];
        After = [ "graphical-session.target" ];
      };
      Service = {
        ExecStart = "${pkgs.llm-agents.handy}/bin/handy --start-hidden";
        Restart = "on-failure";
        RestartSec = 3;
      };
      Install.WantedBy = [ "graphical-session.target" ];
    };
  };
}
