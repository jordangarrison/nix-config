# How this repo is organized

This repo uses the [dendritic pattern](https://github.com/mightyiam/dendritic):
one file, one job, on every platform. Why and how we got here:
`docs/plans/2026-12-28-dendritic-migration.md`.

```text
flake.nix   inputs only
flake/      plumbing: the `features` and `hosts` options, overlays, deploy, checks
features/   what a machine can do
hosts/      which features each machine has, and facts about that machine
packages/   package definitions (callPackage), not imported automatically
users/jordangarrison/  content linked from the live checkout (Doom, skills, agents)
```

## Files import themselves

Every `.nix` file below `flake/`, `features/`, and `hosts/` is a flake-parts
module and is imported automatically. There is no import list to edit.

- The path is only a name. Move or split a file freely.
- A path that contains `/_` is skipped. Use it for a `.nix` file that is not a
  flake-parts module, such as `_hardware-configuration.nix`.
- A new file must be known to Git (`git add`), or the flake does not see it.

## Features

```nix
# features/desktop/example.nix
{ config, inputs, ... }: {
  features.example = {
    includes = [ config.features.fonts ];       # comes with this feature
    nixos = { pkgs, ... }: { /* NixOS */ };
    darwin = { /* nix-darwin */ };
    home = { /* Home Manager, every platform */ };
    homeLinux = { /* Home Manager, Linux only */ };
    homeDarwin = { /* Home Manager, macOS only */ };
  };
}
```

Rules:

1. **Listing a feature turns it on.** Do not add an `enable` flag.
2. **Several files may add to one feature.** Their parts merge. Split a large
   feature into small files this way: `features/shell/zsh.nix` and
   `features/shell/atuin.nix` both add to `features.shell.home`.
3. **Aim for less than 150 lines per file.** Long data, such as keybindings, may
   be longer.
4. **Do not name every small thing.** Make a separate feature only when some
   machine wants it without the others.
5. **Take `inputs` from the top of the file**, not from the inner module.
6. **Use the platform slots** instead of `isLinux` and `isDarwin` checks.
7. **Keep everything for a feature together:** overlay, scripts, notes, tests of
   its settings, and its agent skill.
8. An overlay applies to every host. Add it to the top-level `overlays` list.

## Hosts

`hosts/<name>/configuration.nix` lists the features and holds facts that are
true for that machine only: disks, hardware, host name. Other files in the
directory may add to the same host, as `hosts/endeavour/jagpi.nix` does.

## Check a refactor

A refactor must not change what a machine gets.

```bash
ci/snapshot/snapshot.sh /tmp/before      # on the old commit
ci/snapshot/snapshot.sh /tmp/after       # on the new commit
diff -r -I '"drv":' /tmp/before /tmp/after
```

The diff must be empty. `drv` may change, because the order of list items
depends on the order of imports. To see why it changed, run
`nix run nixpkgs#nix-diff -- OLD.drv NEW.drv`.
