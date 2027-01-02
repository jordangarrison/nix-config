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
   For a clear fleet deploy request, verify committed HEAD and use
   `nix run .#deploy-always-on-hc -- --yes` on endeavour. Add `--all` for
   Opportunity and `--no-mac` for Linux only. Add `--boot` when the update
   changes the kernel, systemd, or NetworkManager: it installs for the next
   restart, and each host then needs one. If scope or consent is unclear,
   ask once in chat before launch. Never use `--yes` for build/test-only
   requests or when Jordan wants to inspect before switching. `--yolo` alone
   does not authorize activation. Manual switch gates still apply.
3. Report the revision, target hosts, detached terminal ID/name, command result,
   and service checks. If the session disconnects, reconnect and inspect that
   terminal and the targets before deciding whether to retry. Monitor the run;
   give the exact attach command if human input is needed, not as a routine
   confirmation step.
