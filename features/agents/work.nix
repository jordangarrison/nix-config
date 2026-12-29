# FloSports' Executor gateways. Only for hosts allowed to reach work.
{
  features.work.home.programs.mcp.servers = {
    executor-flo.url = "https://executor.flostag-us-west-2.flokubernetes.com/mcp";
    # Executor v2 for FloSports. Runs next to v1 (executor-flo) while
    # integrations move over; skills still use v1.
    executor-flo-v2.url = "https://executor.flosports.tv/mcp";
  };
}
