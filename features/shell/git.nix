{
  features.shell.home = { pkgs, ... }: {
    home.packages = with pkgs; [
      ghq
      git
      git-crypt
      diff-so-fancy
      lazygit
      stack-cli # Squash-safe stacked PR/MR repair CLI (kitlangton/stack), installs `stack`
      gi # gitignore template fetcher
    ];

    programs.gh = {
      enable = true;
      settings.git_protocol = "ssh";
      extensions = with pkgs; [ gh-dash master.gh-stack ];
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

    # The oh-my-zsh git plugin provides gst, gco, gp, gl, gaa, and so on.
    home.shellAliases = {
      c = "git commit -m";
      gss = "git status --short";
      pu = "git push -u origin $(git rev-parse --abbrev-ref HEAD)";
      p = "git pull";
      gd = "${pkgs.git}/bin/git diff --color | ${pkgs.diff-so-fancy}/bin/diff-so-fancy | less --tabs=4 -RFX";
      gdca = "${pkgs.git}/bin/git diff --color --cached | ${pkgs.diff-so-fancy}/bin/diff-so-fancy | less --tabs=4 -RFX";
      gogroot = "cd $(git rev-parse --show-toplevel)";
      gitconfig = "$EDITOR ~/.gitconfig";
    };
  };
}
