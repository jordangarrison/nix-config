# Pi's settings.json is mutable: pi itself writes it at runtime (model picker,
# `pi install`), so this module owns the file as a regular file and deep-merges
# the declarative values into it on activation instead of linking the store.
#
# Two consequences of the merge:
#
# - Objects merge key by key, but arrays are replaced wholesale. Declaring
#   `packages` therefore discards anything `pi install` added to that array at
#   the next activation. Leave an array undeclared to let pi own it.
# - The merge only adds and overwrites; it never prunes. Removing a key here
#   leaves the last written value in the file, so drop it from the file by hand
#   when a declarative setting is retired.
#
# Rolling back to a generation from when Home Manager linked this file fails on
# a machine that already has `~/.pi/agent/settings.json.backup`: Home Manager
# wants to back up the now-unmanaged regular file and refuses to clobber the
# existing backup (check-link-targets.sh). Remove that stale backup first, then roll back.
{
  features.agents.home = { config, lib, pkgs, ... }:
  let
    jsonFormat = pkgs.formats.json { };
    settingsPath = "${config.home.homeDirectory}/.pi/agent/settings.json";
    settingsFile = jsonFormat.generate "pi-settings.json" config.programs.pi.settings;

    validateManagedSettingsSymlink = path: ''
      linkTarget="$(${lib.getExe' pkgs.coreutils "readlink"} ${lib.escapeShellArg path})"
      case "$linkTarget" in
        /nix/store/*-home-manager-files/.pi/agent/settings.json) ;;
        *)
          echo "Refusing to replace non-Home-Manager settings symlink: ${path} -> $linkTarget" >&2
          exit 1
          ;;
      esac
    '';

    # Both writers run in a subshell: Home Manager installs its own EXIT trap for
    # the new generation's GC root right before the activation commands, so
    # clearing a local trap here would disarm that cleanup for everything after.
    writeSettingsAtomically = path: source: ''
      (
        piSettingsTmp="$(${lib.getExe' pkgs.coreutils "mktemp"} \
          "$(dirname ${lib.escapeShellArg path})/.settings.json.home-manager.XXXXXX")"
        trap '${lib.getExe' pkgs.coreutils "rm"} -f "$piSettingsTmp"' EXIT
        ${source}
        ${lib.getExe' pkgs.coreutils "mv"} -f "$piSettingsTmp" ${lib.escapeShellArg path}
      )
    '';

    migrateManagedSettingsSymlink = path: ''
      if [ -L ${lib.escapeShellArg path} ]; then
        ${validateManagedSettingsSymlink path}

        if [ ! -e ${lib.escapeShellArg path} ]; then
          # Verified above as Home Manager's own link, and it can only have held
          # declarative values that the merge re-applies moments later, so drop
          # it rather than wedging this and every later activation.
          if [[ -v DRY_RUN ]]; then
            echo "Would remove dangling Home Manager settings symlink: ${path} -> $linkTarget"
          else
            ${lib.getExe' pkgs.coreutils "rm"} -f ${lib.escapeShellArg path}
          fi
        elif ! ${lib.getExe pkgs.jq} -e . ${lib.escapeShellArg path} >/dev/null; then
          echo "Refusing to migrate invalid JSON from ${path}" >&2
          exit 1
        elif [[ -v DRY_RUN ]]; then
          echo "Would migrate Home Manager settings symlink to a writable file: ${path}"
        else
          ${writeSettingsAtomically path ''cat ${lib.escapeShellArg path} > "$piSettingsTmp"''}
        fi
        unset linkTarget
      fi
    '';

    mergeMutableJson = path: staticSettings: ''
      if [ -L ${lib.escapeShellArg path} ]; then
        ${validateManagedSettingsSymlink path}
      fi

      if [[ -v DRY_RUN ]]; then
        echo "Would deep-merge declarative Pi settings into ${path}"
      else
        mkdir -p "$(dirname ${lib.escapeShellArg path})"

        # A partial write from pi leaves an empty or non-object file; treat the
        # empty case as "no runtime settings yet" and refuse the rest by name,
        # rather than letting jq fail mid-merge with an anonymous error.
        if [ -s ${lib.escapeShellArg path} ]; then
          if ! dynamic="$(${lib.getExe pkgs.jq} -c \
            'if type == "object" then . else halt_error(1) end' ${lib.escapeShellArg path})"; then
            echo "Refusing to overwrite invalid or non-object JSON in ${path}" >&2
            exit 1
          fi
        else
          dynamic='{}'
        fi

        static="$(cat ${lib.escapeShellArg staticSettings})"
        merged="$(${lib.getExe pkgs.jq} -n ${lib.escapeShellArg "$dynamic * $static"} \
          --argjson dynamic "$dynamic" \
          --argjson static "$static")"

        ${writeSettingsAtomically path ''printf '%s\n' "$merged" > "$piSettingsTmp"''}
        unset dynamic static merged
      fi
      unset linkTarget
    '';

    # One-shot cleanup of extensions the retired Orca module used to write into
    # this same mutable directory. Drop this list (and its activation entry) after
    # 2026-11-01, by which point every machine has activated at least once.
    obsoleteOrcaExtensions = [
      "orca-agent-status.ts"
      "orca-prefill.ts"
      "orca-titlebar-spinner.ts"
    ];

    removeObsoleteOrcaExtension = name: ''
      orcaExtension=${lib.escapeShellArg "${config.home.homeDirectory}/.pi/agent/extensions/${name}"}
      if [ -f "$orcaExtension" ] && [ ! -L "$orcaExtension" ] \
        && ${lib.getExe pkgs.gnugrep} -Fqx '// @orca-managed-pi-extension' "$orcaExtension"; then
        if [[ -v DRY_RUN ]]; then
          echo "Would remove obsolete Orca-managed Pi extension: $orcaExtension"
        else
          ${lib.getExe' pkgs.coreutils "rm"} -f "$orcaExtension"
        fi
      fi
      unset orcaExtension
    '';
  in
  {
    options.programs.pi.settings = lib.mkOption {
      type = jsonFormat.type;
      default = { };
      description = "Settings merged into ~/.pi/agent/settings.json on activation. Declared values win.";
    };

    config.home.activation = {
      piSettingsSymlinkMigration = lib.hm.dag.entryBetween [ "linkGeneration" ] [ "writeBoundary" ] (
        migrateManagedSettingsSymlink settingsPath
      );

      piSettingsActivation = lib.hm.dag.entryAfter [ "linkGeneration" ] (
        mergeMutableJson settingsPath settingsFile
      );

      piRemoveObsoleteOrcaExtensions = lib.hm.dag.entryAfter [ "linkGeneration" ] (
        lib.concatMapStringsSep "\n" removeObsoleteOrcaExtension obsoleteOrcaExtensions
      );
    };
  };
}
