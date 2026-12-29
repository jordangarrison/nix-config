# pstack, from the Cursor tree, not harness/pstack/claude-code: that
# copy only adds a link to ../../docs/harness, which breaks once each
# skill is copied alone. Skipped: tdd (mattpocock's tdd is kept).
# Not installed: the plugin's agents/ (poteto-agent, comment-sicko)
# that poteto-mode and no-comments spawn. make-bot-ui needs Cursor
# Automations.
{ inputs, ... }: {
  features.agents.home = { lib, ... }: {
    # Use pstack's own lookup path; keep the sheet out of global agent context.
    home.file.".cursor/rules/pstack-models.mdc".source = ../../users/jordangarrison/agents/pstack-models.md;

    programs.agent-skills.external = lib.genAttrs [
      "architect"
      "arena"
      "automate-me"
      "benchmark-checklist"
      "blast-radius"
      "bro"
      "correct"
      "create-formal-verification-skill"
      "create-verification-skill"
      "figure-it-out"
      "how"
      "in-your-own-words"
      "interrogate"
      "ketchup"
      "ketchup-video"
      "maintain-formal-verification-skill"
      "maintain-verification-skill"
      "make-bot-ui"
      "no-comments"
      "poteto-help"
      "poteto-mode"
      "principle-attack-the-premise"
      "principle-boundary-discipline"
      "principle-build-the-lever"
      "principle-encode-lessons-in-structure"
      "principle-exhaust-the-design-space"
      "principle-experience-first"
      "principle-explain-the-number"
      "principle-fix-root-causes"
      "principle-foundational-thinking"
      "principle-guard-the-context-window"
      "principle-laziness-protocol"
      "principle-make-operations-idempotent"
      "principle-migrate-callers-then-delete-legacy-apis"
      "principle-minimize-reader-load"
      "principle-model-the-domain"
      "principle-never-block-on-the-human"
      "principle-outcome-oriented-execution"
      "principle-prove-it-works"
      "principle-redesign-from-first-principles"
      "principle-separate-before-serializing-shared-state"
      "principle-sequence-verifiable-units"
      "principle-subtract-before-you-add"
      "principle-test-behavior-not-implementation"
      "principle-type-system-discipline"
      "recall"
      "reflect"
      # setup-pstack is local: Home Manager owns the model sheet.
      "sharpen"
      "show-me-your-work"
      "statechart"
      "swarm"
      "teach"
      "technical-writing"
      "typescript-best-practices"
      "unslop"
      "why"
    ] (name: "${inputs.cursor-plugins}/pstack/skills/${name}");
  };
}
