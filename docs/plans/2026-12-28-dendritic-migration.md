# Dendritic migration: research and proposed layout

Status: **done**. The decision is in `docs/adr/008-dendritic-features.md` and the
rules are in `docs/architecture.md`. The rest of this file is the original
proposal.

Decisions so far:

- Replace the `userApps` enable flags with features.
- Do the migration on one branch and merge once.
- Structure: option A, our own `features` option.
- Small files that import themselves. Nearly a no-op: any change in what a host
  gets must be explained.

## Why

`flake.nix` has 975 lines. Most of it is five long host lists that repeat each
other. One feature is spread over many places. Niri, for example, needs:

- a line in the host's `modules` list (`modules/nixos/niri-desktop.nix`)
- a line in `home-manager.users.jordangarrison.imports` (`modules/home/niri`)
- both lines again for each host that uses it

An app toggle such as `herdr` needs an option in `users/jordangarrison/nixos.nix`,
a line per host in `flake.nix`, and `userApps.herdr.enable or false` checks in
`users/jordangarrison/home.nix` (1604 lines).

## What dendritic means

Every `.nix` file is a module of one top-level configuration. Each file owns
**one feature for all platforms** (NixOS, nix-darwin, Home Manager). A host is
a list of features. Files are imported automatically, so paths are only names.

Sources: [the pattern](https://github.com/mightyiam/dendritic),
[author's config](https://github.com/mightyiam/infra),
[Pol Dellaiera's migration](https://not-a-number.io/2025/refactoring-my-infrastructure-as-code-configurations/),
[Doc-Steve's guide](https://github.com/Doc-Steve/dendritic-design-with-flake-parts).

Advice from the pattern's author that applies here:

- Declare your own options for features. Do not only use `flake.modules`.
- Do not pass values through `specialArgs`.
- Importing a feature should enable it. Avoid extra `enable` flags.
- Do not make a named feature for every small file. Merge small ones.
- Exceptions are fine. Package files do not need to be modules.

## Options

| Option | For | Against |
| --- | --- | --- |
| **A. flake-parts + import-tree + our own `features` option** | Hosts list a feature once. About 35 lines of our own code, all visible. | Our schema, not the community one. |
| B. flake-parts + stock `flake.modules.<class>.<name>` | Most common in examples. | Each host wires NixOS and Home Manager parts separately. The stock module sets no `key`, so a feature that is imported twice is applied twice. |
| C. Den / flake-aspects | Feature dependencies and host/user context built in. | A framework to learn and track. More than this repo needs. |

**Recommendation: A.**

## Proposed layout

```text
flake.nix            inputs, plus one mkFlake call
flake/               top-level plumbing: features option, host builders,
                     deploy nodes, checks, package outputs
features/            one file or directory per feature, any platform
  desktop.nix        a bundle: includes gnome, fonts, audio, printing
  niri/              NixOS part + Home Manager part + its docs
  herdr/             package, settings, and its agent skill together
  trilium/           server, backup, desktop client, overlay
hosts/
  opportunity/       feature list, facts, _hardware.nix
packages/            unchanged: callPackage files, not auto-imported
users/jordangarrison/  live-linked content only: doom.d, skills, agents
```

`users/jordangarrison/` keeps its path. Doom, skills, and agent files are
linked from the live checkout by absolute path, so a move would break them.

import-tree ignores any path that contains `/_`. Use that prefix for files that are
not top-level modules, such as `_hardware.nix`.

A feature:

```nix
# features/niri/niri.nix
{ config, ... }: {
  features.niri = {
    includes = [ config.features.desktop-tools ];
    nixos = { pkgs, ... }: { programs.niri.enable = true; };
    home = { ... }: { /* Home Manager part */ };
  };
}
```

A host:

```nix
# hosts/opportunity/opportunity.nix
{ config, ... }: {
  hosts.nixos.opportunity = {
    owner = "jordangarrison";
    features = with config.features; [ desktop niri tablet-mode family work ];
    module = { networking.hostName = "opportunity"; };
  };
}
```

The host builder puts `nixos` parts in the system and `home` parts in the
owner's Home Manager. The Mac and `normandy` use the same `home` parts.

## What the spike proved

Run in a scratch clone, on the current lock file.

| Test | Result |
| --- | --- |
| All 11 configurations evaluate locally | Yes, about 3 minutes in total |
| Unrelated source edit changes a system `drvPath` | No |
| Wrap the current flake in flake-parts | All 11 `drvPath`s **identical** |
| Move `opportunity` to a `features` list (niri, tablet-mode, fonts, desktop bundle) | Hash changed, by order only. Same 313 system, 221 home, and 15 font packages |
| Build `system-path` before and after (first version, without the host builder) | Contents identical |
| Feature reached twice through a bundle | Counted once |
| Home Manager module in a NixOS slot | Clear class error |
| Misspelled feature | `attribute 'nirii' missing` |
| Remove `specialArgs` at once | **Fails**: infinite recursion |

Not tested: the Darwin and standalone Home Manager builders, converting
`userApps`, and any activation on a real machine.

Two rules follow:

1. **Keep `specialArgs.inputs` as a bridge.** Old modules use `inputs` inside
   `imports`. Convert them to take `inputs` from the top level, then remove it.
2. **Expect order-only hash changes.** Steps that only move files must keep
   the same `drvPath`. Steps that rewire must show the same package sets and
   an order-only `nix-diff`.

## Migration steps

All steps go on one branch, with one or more commits per step. Each step must
pass its gate before the next one starts. Old and new styles work side by side,
so the branch stays buildable throughout.

1. **Wrap.** Add flake-parts and import-tree. Add the snapshot script. Move
   deploy, packages, and checks to `flake/`. Gate: identical `drvPath`s.
2. **Host builders.** Add the `features` and `hosts` options. Move each host
   out of `flake.nix`. Bundle the repeated lists: `overlays`, `desktop`,
   `family`. Start with `discovery`, the simplest desktop host.
3. **Cross-platform features.** niri, tablet-mode, hex, t3code, trilium,
   herdr, host-telemetry. These gain the most.
4. **Split `home.nix`.** Shell, git, editors, terminals, agents, MCP, skills.
   Replace `userApps` flags with features.
5. **Endeavour services.** One file each. Mostly mechanical.
6. **Clean up.** Remove `specialArgs`, `userApps`, and `modules/`. Update
   `AGENTS.md`, `README.md`, the runbooks, and add an ADR.

Keep these unchanged: Voyager's no-suspend rule and `machine.type`, the deploy
policy test, the CI stubs, and output names that CI and `nh` use.

## Risks

- **Open PRs.** #101, #132, #199, #200, and #239 change `flake.nix`. #147,
  #200, and #239 change `home.nix`. #199 changes 15+ module files. Merge or
  close these before the branch starts, or port them to the new layout after.
- **Long-lived branch.** Merge `main` into it often. Compare snapshots against
  the merge base, not an old `main`.
- **Implicit scope.** With automatic import, a new file is live at once. It
  only affects a host when the host lists its feature.
- **Tests import module paths directly.** Files in `tests/` that import
  `modules/...` must move with their feature.
