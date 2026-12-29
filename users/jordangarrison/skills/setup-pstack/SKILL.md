---
name: setup-pstack
description: Configure pstack model roles and reasoning budgets in nix-config.
---

# Configure pstack

Home Manager owns `~/.cursor/rules/pstack-models.mdc`. Never overwrite the link.

1. Read the target nix-config checkout's `AGENTS.md` and
   `users/jordangarrison/agents/pstack-models.md`.
2. Check the available models and reasoning levels in the target runtime.
   Edit only the requested roles or budget in that source file.
3. Follow the repo's validation and activation rules. Report the changes and
   whether they are active. `--yolo` does not authorize activation.
