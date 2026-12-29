{
  features.t3code-server.home = { config, lib, osConfig, pkgs, ... }:
    let
      server = osConfig.services.t3code;
      providers = lib.filterAttrs (_: provider: provider.enable) config.programs.t3code.providers;
    in
    {
      options.programs.t3code.providers = lib.mkOption {
        default = { };
        description = "Local ACP instances offered by the manual t3-provider-sync command.";
        type = lib.types.attrsOf (lib.types.submodule {
          options = {
            enable = lib.mkEnableOption "create-only registration";
            displayName = lib.mkOption { type = lib.types.nonEmptyStr; };
            command = lib.mkOption {
              type = lib.types.strMatching "/.+";
              description = "Absolute executable path on the server, not a shell command.";
            };
            args = lib.mkOption {
              type = lib.types.listOf lib.types.str;
              default = [ ];
              description = "Literal arguments. No secrets: these are public Nix store data.";
            };
          };
        });
      };

      config = lib.mkIf (providers != { }) {
        assertions = [
          {
            assertion = server.user == config.home.username;
            message = "Declare T3 providers only for the local T3 server owner.";
          }
          {
            assertion = lib.all (id: builtins.match "[A-Za-z][A-Za-z0-9_-]{0,63}" id != null)
              (builtins.attrNames providers);
            message = "T3 provider IDs must be valid T3 instance slugs.";
          }
        ];

        home.packages = [
          (pkgs.callPackage ../../../packages/t3-provider-sync {
            inherit providers;
            inherit (server) port;
            baseDir = server.dataDir;
            t3 = pkgs.llm-agents.t3code;
          })
        ];
      };
    };
}
