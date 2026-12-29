# Claude Bridge provides Claude Code-backed models to Pi. Point it at the
# Nix-managed CLI because the Agent SDK's bundled binary may not run on NixOS.
{
  features.agents.home = { pkgs, ... }: {
    home.file.".pi/agent/claude-bridge.json".text = builtins.toJSON {
      askClaude.enabled = false;
      provider = {
        plan = "pro";
        longContextExtraUsage = false;
        strictMcpConfig = true;
        pathToClaudeCodeExecutable = "${pkgs.llm-agents.claude-code}/bin/claude";
      };
    };
  };
}
