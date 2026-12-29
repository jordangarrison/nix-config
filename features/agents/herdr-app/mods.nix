# Third-party mods and layouts for the Herdr app, from flake inputs.
{ inputs, ... }:
let
  # Third-party mods with more than one file: copied, not linked (see
  # install-herdr-mods.sh). Name in mods/ -> its folder in a flake input.
  copiedMods = {
    # Issues panel (inputs.herdr-issues; `nix flake update herdr-issues` to
    # update). GitHub issues of the focused terminal's repo, beside Files and
    # Changes. Runs gh, curl and `hc read`; caches issues, avatars and images
    # in ~/.config/herdr-app/data/issues/, which we do not manage.
    issues = "${inputs.herdr-issues}/mods/issues";
    # Vitals window (inputs.herdr-vitals; `nix flake update herdr-vitals`
    # to update). CPU, memory, and disks for this machine or a connected
    # one. First read downloads herdr-vitals onto that machine and runs it.
    # Not the TUI plugin.
    vitals = "${inputs.herdr-vitals}/app/mods/vitals";
    # Linear popup (inputs.herdr-linear; `nix flake update herdr-linear` to
    # update). Copied, not linked: it imports ./look.js and its own SVGs.
    # linear.nix pre-places the Go binary from that same input where the mod's
    # [ -x ] check looks, so the mod does not download a release.
    linear = "${inputs.herdr-linear}/app/mods/linear";
    # jagpi board (see jagpiBoardSrc in layouts.nix). Copied: it imports
    # ./model.js and its siblings.
    jagpi-board = "${inputs.jagpi}/integrations/herdr-app/mods/jagpi-board";
    # Revive (inputs.herdr-revive, pinned to a release tag). Resumes the
    # agent a herdr-core terminal lost to a reboot. Its record lives in
    # `revive.*` terminal labels; it writes no files at runtime. Its pi
    # extension, zsh block and Claude Code hooks are in revive.nix.
    revive = "${inputs.herdr-revive}/mods/revive";
  };
in
{
  features.herdr.home = { config, lib, pkgs, ... }:
  let
    installHerdrT3 = pkgs.writeShellApplication {
      name = "install-herdr-t3";
      runtimeInputs = with pkgs; [
        coreutils
        diffutils
        jq
        rsync
      ];
      text = builtins.readFile ./install-herdr-t3.sh;
    };

    installHerdrMods = pkgs.writeShellApplication {
      name = "install-herdr-mods";
      runtimeInputs = with pkgs; [
        coreutils
        findutils
        rsync
      ];
      text = builtins.readFile ./install-herdr-mods.sh;
    };
  in
  {
    xdg.configFile = {
      # Space folders (inputs.herdr-space-folders; `nix flake update
      # herdr-space-folders` to update). Herdr's main layout with a spaces
      # list that has folders. The mod keeps its folders in
      # ~/.config/herdr-space-folders.json; we do not manage that file. Its
      # next/prev space keys are the layout:main-folders section of keys.json.
      "herdr-app/layouts/main-folders.json".source =
        "${inputs.herdr-space-folders}/layouts/main-folders.json";
      "herdr-app/mods/space-folders/mod.json".source =
        "${inputs.herdr-space-folders}/mods/space-folders/mod.json";
      "herdr-app/mods/space-folders/main.js".source =
        "${inputs.herdr-space-folders}/mods/space-folders/main.js";
      # main-issues: Herdr's main layout with the issues panel (copiedMods)
      # and its button.
      "herdr-app/layouts/main-issues.json".source = "${inputs.herdr-issues}/layouts/main-issues.json";
    };

    # Herdr T3 layout (inputs.herdr-t3; `nix flake update herdr-t3` to update).
    # Copied, not linked: see install-herdr-t3.sh. This step owns the t3-*
    # mods and layouts/herdr-t3.*; local edits to them are replaced.
    home.activation.herdrT3 = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
      run ${lib.getExe installHerdrT3} ${inputs.herdr-t3} "${config.xdg.configHome}/herdr-app"
    '';

    # After linkGeneration, so the old generation's links are gone first.
    home.activation.herdrMods = lib.hm.dag.entryAfter [ "linkGeneration" ] ''
      run ${lib.getExe installHerdrMods} "${config.xdg.configHome}/herdr-app" ${
        lib.escapeShellArgs (lib.mapAttrsToList (name: src: "${name}=${src}") copiedMods)
      }
    '';
  };
}
