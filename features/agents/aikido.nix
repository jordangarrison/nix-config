# Aikido code scanning, as a local MCP server. See mcp.nix for why it is not
# behind Executor.
{
  features.aikido.home = { lib, pkgs, ... }: {
    programs.mcp.servers.aikido.command = lib.getExe pkgs.aikido-mcp;
  };
}
