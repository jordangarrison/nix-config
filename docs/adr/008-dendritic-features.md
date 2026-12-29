# ADR 008: Organize the repo by feature (dendritic pattern)

- Status: Accepted
- Date: 2026-12-28

## Context

`flake.nix` had 975 lines and `users/jordangarrison/home.nix` had 1604. Each
host repeated the same module list. One capability, such as Niri, was spread
over a NixOS module, a Home Manager module, an option, and a line per host.

## Decision

Use flake-parts with import-tree. Every `.nix` file below `flake/`,
`features/`, and `hosts/` is a top-level module that imports itself. Our own
`features` option (`flake/features.nix`) holds one capability for all platforms.
A host is a list of features.

We did not use:

- **Stock `flake.modules`**: each host would still wire the NixOS and Home
  Manager parts separately, and a module imported twice would apply twice.
- **Den**: it solves many users on many hosts. We have one main user, and it is
  a large, fast-moving dependency.

## Consequences

- To add something, add a file. There is no import list.
- Listing a feature enables it. The `userApps` flags are gone.
- A file with a mistake breaks every host, because all files are read. CI
  evaluates every host, so it is found early.
- A feature that no host lists is not evaluated, so it can break unnoticed.
- An overlay applies to every host.
- `inputs` still goes through `specialArgs`, for modules that need it in their
  own `imports`.

The move was a no-op: every derivation differed only in list order.
`ci/snapshot` repeats that check for later refactors.
