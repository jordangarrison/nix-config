{
  features.cloudflare-otel.nixos = { pkgs, ... }:
    let
      receiver = "127.0.0.1:4321";
      ingress = pkgs.rustPlatform.buildRustPackage {
        pname = "cloudflare-otel";
        version = "1.0.0";
        src = ./.;
        cargoLock.lockFile = ./Cargo.lock;
      };
    in
    {
      services.opentelemetry-collector.settings = {
        receivers."otlp/cube".protocols.http.endpoint = receiver;
        service.pipelines."traces/cube" = {
          receivers = [ "otlp/cube" ];
          processors = [ "memory_limiter" "batch" ];
          exporters = [ "otlphttp/maple" ];
        };
      };

      systemd.services.cloudflare-otel = {
        description = "Cube Coach OTLP trace ingress";
        wantedBy = [ "multi-user.target" ];
        requires = [ "maple-secrets.service" ];
        wants = [ "opentelemetry-collector.service" ];
        after = [ "maple-secrets.service" "opentelemetry-collector.service" ];
        serviceConfig = {
          ExecStart = "${ingress}/bin/cloudflare-otel http://${receiver}/v1/traces";
          LoadCredential = "token:/var/lib/maple-secrets/cloudflare-otel-token";
          DynamicUser = true;
          Restart = "on-failure";
          ProtectHome = true;
          PrivateDevices = true;
          IPAddressDeny = "any";
          IPAddressAllow = "localhost";
          MemoryMax = "192M";
          LimitCORE = 0;
        };
      };
    };
}
