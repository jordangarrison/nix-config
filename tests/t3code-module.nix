# nix eval --json --impure --expr 'import ./tests/t3code-module.nix { flake = builtins.getFlake (toString ./.); }'
{ flake }:
let
  inherit (flake.inputs.nixpkgs) lib;
  mkSystem = extra: lib.nixosSystem {
    system = "x86_64-linux";
    specialArgs.inputs = flake.inputs;
    modules = [
      { nixpkgs.overlays = [ flake.overlays.default ]; }
      flake.features.t3code-server.nixos
      {
        users.users.developer = {
          isNormalUser = true;
          home = "/home/developer";
          group = "users";
        };
        system.stateVersion = "25.05";
      }
      extra
    ];
  };
  enabled = (mkSystem {
    services.t3code = { user = "developer"; otlpEndpoint = lib.mkForce null; };
  }).config;
  withOtlp = (mkSystem {
    services.t3code = {
      user = "developer";
      otlpEndpoint = lib.mkForce "http://127.0.0.1:4320/";
    };
  }).config;
  service = enabled.systemd.services.t3code;
  otlpService = withOtlp.systemd.services.t3code;
  host = flake.nixosConfigurations.endeavour.config;
  jagpi = host.home-manager.users.jordangarrison.services.jagpi;
  providers = host.home-manager.users.jordangarrison.programs.t3code.providers;
  proxy = host.services.nginx.virtualHosts."t3code.jordangarrison.dev";
  results = {
    jagpiDaemon = jagpi.enable && jagpi.instance == "default";
    jagpiT3Workers = jagpi.workers.platform == "t3code";
    jagpiAcpDisabled = !jagpi.acp.enable && !(jagpi.settings.acp.t3Mcp or false);
    noJagpiProvider = !(providers ? jagpi);
    noFreehandProvider = !(providers ? freehand);
    noServiceWithoutFeature = !(flake.nixosConfigurations.opportunity.config.systemd.services ? t3code);
    runsAtBoot = builtins.elem "multi-user.target" service.wantedBy;
    nonRoot = service.serviceConfig.User == "developer";
    home = service.environment.HOME == "/home/developer";
    loopbackOnly = lib.hasInfix "127.0.0.1" service.serviceConfig.ExecStart;
    separateState = lib.hasInfix "/home/developer/.local/share/t3code-server" service.serviceConfig.ExecStart;
    agentCliTargetsServer = service.environment.T3CODE_HOME == "/home/developer/.local/share/t3code-server";
    jagpiCliTargetsServer = builtins.elem
      "T3CODE_HOME=${host.services.t3code.dataDir}"
      (lib.toList host.home-manager.users.jordangarrison.systemd.user.services.jagpi-default.Service.Environment);
    privateState = enabled.systemd.tmpfiles.settings."10-t3code"."/home/developer/.local/share/t3code-server".d.mode == "0700";
    privateFiles = service.serviceConfig.UMask == "0077";
    noPairingInJournal = service.serviceConfig.StandardOutput == "null";
    stopAgentsTogether = service.serviceConfig.KillMode == "control-group";
    noFirewallPort = !(builtins.elem 3773 enabled.networking.firewall.allowedTCPPorts);
    https = proxy.forceSSL && proxy.useACMEHost == "t3code.jordangarrison.dev";
    websockets = proxy.locations."/".proxyWebsockets;
    correctBackend = proxy.locations."/".proxyPass == "http://127.0.0.1:3773";
    tailnetOnly = lib.hasInfix "allow 100.64.0.0/10;" proxy.locations."/".extraConfig
      && lib.hasInfix "deny all;" proxy.locations."/".extraConfig;
    executorMcpOnly = lib.all (path:
      lib.hasInfix "allow 10.255.73.2;" proxy.locations."= ${path}".extraConfig
      && lib.hasInfix "deny all;" proxy.locations."= ${path}".extraConfig
    ) [ "/mcp" "/.well-known/oauth-protected-resource/mcp" "/.well-known/oauth-authorization-server" "/oauth/mcp/register" "/oauth/mcp/token" ]
      && !(lib.hasInfix "allow 10.255.73.2;" proxy.locations."/".extraConfig)
      && !(proxy.locations ? "= /oauth/mcp/authorize");
    otlpDisabledByDefault = !(service.environment ? T3CODE_OTLP_TRACES_URL)
      && !(service.environment ? T3CODE_OTLP_METRICS_URL)
      && !(service.environment ? T3CODE_OTLP_LOGS_URL);
    otlpScopedToT3code = otlpService.environment.T3CODE_OTLP_TRACES_URL == "http://127.0.0.1:4320/v1/traces"
      && otlpService.environment.T3CODE_OTLP_METRICS_URL == "http://127.0.0.1:4320/v1/metrics"
      && otlpService.environment.T3CODE_OTLP_LOGS_URL == "http://127.0.0.1:4320/v1/logs"
      && !(otlpService.environment ? OTEL_EXPORTER_OTLP_ENDPOINT);
  };
in
assert lib.assertMsg (lib.all (x: x) (builtins.attrValues results)) "T3 Code module checks failed";
results
