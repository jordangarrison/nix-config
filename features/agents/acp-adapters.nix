# ACP adapter binaries (claude, codex, pi) for editors that drive agents.
{
  features.agents.home = {
    imports = [ ../../modules/home/acp-adapters ];
    programs.acp-adapters.enable = true;
  };
}
