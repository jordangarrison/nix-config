# Any backup that fails, from this feature or another, leaves a marker on Gemini.
{
  features.core-backups.nixos = { config, lib, pkgs, ... }:
    let
      inherit (import ./_lib.nix { inherit config lib pkgs; }) alert mkScript mount privateLocalUnit;
      notify = mkScript "backup-failure-marker" [ ] { } ''
        unit=$1
        printf '<3>Backup unit failed: %s. See the unit journal.\n' "$unit" >&2
        # Log even without Gemini. Never write a fallback marker to the root disk.
        if ! cd "$gemini" || ! mountpoint -q . || [[ $(stat -c %d .) == "$(stat -c %d /)" ]]; then
          echo 'No failure marker written: Gemini is not mounted on a separate filesystem.' >&2
          exit 0
        fi
        enter_gemini
        mkdir -p -m 0755 -- backups
        enter_backup_dir
        [[ ! -L FAILED ]] || fail 'Gemini failure marker directory is a symlink.'
        install -d -m 0700 -- FAILED
        [[ $(stat -c %d FAILED) == "$(stat -c %d .)" ]] || fail 'Failure marker directory is not on Gemini.'
        date -u --iso-8601=seconds > "FAILED/$(date -u +%Y%m%dT%H%M%S%NZ)-$unit"
      '';
    in
    {
      systemd.services = lib.mkMerge [
        (alert [ "trilium-backup" "restic-backups-trilium" "restic-backups-trilium-check" "forgejo-dump" ])
        {
          "backup-failed@" = {
            description = "Record backup failure for %i";
            after = [ mount ];
            serviceConfig = privateLocalUnit // {
              ExecStart = "${lib.getExe notify} %i";
            };
          };
        }
      ];
    };
}
