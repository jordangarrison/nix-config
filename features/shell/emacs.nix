{
  features.shell.home = { config, lib, pkgs, ... }: let
    emacsclient = "${config.programs.emacs.package}/bin/emacsclient -a emacs";
    # Linked directly to the repo, not via the Nix store, for live editing.
    doom = file: {
      name = ".doom.d/${file}";
      value.source = config.lib.file.mkOutOfStoreSymlink
        "${config.home.homeDirectory}/dev/jordangarrison/nix-config/users/jordangarrison/tools/doom.d/${file}";
    };
  in {
    programs.emacs.enable = true;

    # Tree-sitter grammars for Emacs
    home.packages = [ pkgs.emacsPackages.treesit-grammars.with-all-grammars ];

    home.file = lib.listToAttrs (map doom [ "init.el" "packages.el" "config.org" "themes" ]) // {
      ".emacs.d/init.el".text = ''
        (load "default.el")
      '';
    };

    home.shellAliases = {
      ec = "${emacsclient} -nw";
      e = "${emacsclient} -nw";
      ee = "${emacsclient} -nw $(${pkgs.fd}/bin/fd --type f | ${pkgs.fzf}/bin/fzf --preview '${pkgs.bat}/bin/bat --style=numbers --color=always --line-range :500 {}')";
      eg = emacsclient;
    };
  };

  features.shell.homeLinux = { config, lib, pkgs, ... }: let
    emacs = config.programs.emacs.package;
    doomDir = "${config.home.homeDirectory}/.emacs.d";
  in {
    # Native Wayland support (fixes blurry text with fractional scaling)
    programs.emacs.package = pkgs.emacs-pgtk;

    home.packages = [ pkgs.emacsPackages.sqlite3 ];

    # Doom caches Emacs' absolute load-path, including Nix store paths, in an
    # init file keyed only by the Emacs version. Rebuild that cache when Nix
    # changes the store path without changing the version. A new Emacs version
    # makes Doom ask before it rebuilds packages; --force answers yes, because
    # nobody can answer during activation.
    home.activation.doomSyncOnEmacsChange = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
      doom_cli="${doomDir}/bin/doom"
      doom_init="${doomDir}/.local/etc/@/init.${lib.versions.majorMinor emacs.version}.el"

      if [[ -x "$doom_cli" ]] \
        && { [[ ! -f "$doom_init" ]] || ! ${pkgs.gnugrep}/bin/grep -Fq "${emacs}" "$doom_init"; }
      then
        echo "Doom cache references an old Emacs store path; running doom sync -U"
        if ! run ${pkgs.coreutils}/bin/env \
          PATH="${lib.makeBinPath [
            config.programs.emacs.finalPackage
            pkgs.bash
            pkgs.coreutils
            pkgs.findutils
            pkgs.git
            pkgs.gnugrep
            pkgs.gnused
          ]}:$PATH" \
          "$doom_cli" sync -U --force
        then
          echo "Doom sync failed; Emacs daemon may not start" >&2
        fi
      fi
    '';
  };
}
