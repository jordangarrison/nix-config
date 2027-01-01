{ config, ... }: {
  # Everything the home server runs.
  features.homelab.includes = with config.features; [
    # Shared infrastructure
    nginx nginx-tracing cloudflared postgres blocky core-backups
    # Observability
    maple otel-collector cloudflare-otel isp-snitch
    # Code and agents
    forgejo forgejo-runner agentsview executor garage-hub t3code-server sre-claude-auto-runner
    # Home and family
    home-assistant jellyfin norish searx trilium lakeline-cg
    # Games
    bingo tic-tac-toe-4-in-a-row
  ];
}
