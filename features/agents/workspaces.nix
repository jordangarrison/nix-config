# Workspace routers.
#
# One generic ROUTER.md (tracked in this repo) serves every workspace folder
# under ~/dev as its AGENTS.md, via out-of-store symlinks — edits are live
# without a rebuild. Workspace-specific content lives NEXT TO the symlink,
# where the router tells agents to look:
#
#   <ws>/AGENTS.md      -> ROUTER.md (this file, out-of-store symlink)
#   <ws>/CLAUDE.md      -> ROUTER.md (this file)
#   <ws>/.workspace.json   generated repo inventory (workspace-inventory
#                          skill; never managed here)
#   <ws>/ADDITIONS.md      workspace-specific conventions. Either symlinked
#                          from this repo (listed below) or a plain local
#                          untracked file, for work workspaces whose content
#                          must stay out of this public repo. The router
#                          reads whichever is present.
{
  features.agents.home = { config, lib, ... }:
  let
    router = "${config.agentsLive}/ROUTER.md";
    additions = "${config.agentsLive}/workspaces";

    # Path below the home directory -> live file.
    liveFiles = {
      # CLAUDE.md points at the router directly (not at the sibling AGENTS.md)
      # to keep the resolution chain short — some tools are picky about
      # multi-hop symlinks.
      "dev/jordangarrison/AGENTS.md" = router;
      "dev/jordangarrison/CLAUDE.md" = router;
      "dev/jordangarrison/ADDITIONS.md" = "${additions}/jordangarrison-additions.md";

      # Its additions stay a local untracked file (work content, public repo).
      "dev/flocasts/AGENTS.md" = router;
      "dev/flocasts/CLAUDE.md" = router;

      "dev/kartingcoach/AGENTS.md" = router;
      "dev/kartingcoach/CLAUDE.md" = router;
      "dev/kartingcoach/ADDITIONS.md" = "${additions}/kartingcoach-additions.md";
    };
  in
  {
    home.file = lib.mapAttrs (_: path: {
      source = config.lib.file.mkOutOfStoreSymlink path;
      force = true; # adopt the pre-nix regular file
    }) liveFiles;

    # See the equivalent block in claude-code.nix for rationale.
    home.activation.agentWorkspacesLivePathCheck = lib.hm.dag.entryBefore [ "checkLinkTargets" ] ''
      for p in ${lib.escapeShellArgs (lib.unique ([ router ] ++ lib.attrValues liveFiles))}; do
        if [[ ! -e "$p" ]]; then
          if [[ -n "''${AGENTS_LIVE_ALLOW_DANGLING:-}" ]]; then
            warnEcho "programs.agent-workspaces: live path missing (allowed by AGENTS_LIVE_ALLOW_DANGLING): $p"
          else
            errorEcho "programs.agent-workspaces: live path does not exist: $p"
            errorEcho "Merge/pull this content into the canonical checkout first, or set AGENTS_LIVE_ALLOW_DANGLING=1 to proceed anyway."
            exit 1
          fi
        fi
      done
    '';
  };
}
