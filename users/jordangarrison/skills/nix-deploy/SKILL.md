---
name: nix-deploy
description: >-
  Deploy nix-config safely: use for deploy-rs, deploy-always-on, or nh switch,
  including live tests and fleet deployments from T3 Code or jagpi.
---

# Deploy nix-config

1. Locate the nix-config checkout for the requested revision. Read its
   `AGENTS.md` and `docs/runbooks/deploy.md`, including **Deploy from T3 Code or
   jagpi**, before running any activation command. Those files own the host
   selection, approval gates, detached-terminal command, and recovery procedure.
2. Follow the runbook's validation and activation path for the requested host.
   `--yolo` skips only skill-level interactivity; it does not grant activation
   permission or bypass the runbook's operator gate.
3. Report the revision, target hosts, detached terminal ID/name, command result,
   and service checks. If the session disconnects, reconnect and inspect that
   terminal and the targets before deciding whether to retry.
