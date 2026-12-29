{
  features.shell.home = { config, lib, pkgs, ... }: let
    borkedNs = pkgs.writeTextFile {
      name = "borked-ns";
      text = builtins.readFile ../../users/jordangarrison/tools/scripts/borked-ns.sh;
    };
  in {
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
      # One block, because order matters: a dumb terminal must return first.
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
        source ${borkedNs}
      '';
    };

    home.shellAliases = {
      l = "ls -ltarh";
      ll = "ls -lh";
      la = "ls -a";
      lt = "ls -ltrh";
      dev = "cd $DEV_PATH";
      zshconfig = "$EDITOR ~/.zshrc";
    };
  };
}
