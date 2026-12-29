# Where hand-authored agent content (AGENTS.md, rules, the router) is linked
# from: the live checkout, not the store, so edits are live without a rebuild.
# Settings that the tools change at runtime are merged on activation, never
# made read-only. See docs/plans/nixify-agent-configs.md.
{
  features.agents.home = { config, lib, ... }: {
    options.agentsLive = lib.mkOption {
      type = lib.types.str;
      readOnly = true;
      default = "${config.home.homeDirectory}/dev/jordangarrison/nix-config/users/jordangarrison/agents";
      description = "users/jordangarrison/agents in the live checkout.";
    };
  };
}
