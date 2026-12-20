{ flake }:
let
  inherit (flake.inputs.nixpkgs) lib;
  cfg = flake.nixosConfigurations.endeavour.config;
  collector = cfg.services.opentelemetry-collector;
  settings = collector.settings;
  unit = cfg.systemd.services.opentelemetry-collector;
  results = {
    enabled = collector.enable && collector.package.pname == "otelcol-contrib";
    localExport = settings.exporters."otlphttp/maple".endpoint == "http://127.0.0.1:4318";
    noStoreSecret = settings.exporters."otlphttp/maple".headers."x-maple-ingest-key" == "\${env:MAPLE_INGEST_KEY}";
    runtimeCredential = unit.serviceConfig.LoadCredential == [ "ingest-key:/var/lib/maple-secrets/ingest-key" ];
    buildValidation = collector.validateConfigFile && collector.validateConfigOverrides != [ ];
    ordering = lib.elem "maple.service" unit.after && lib.elem "maple-secrets.service" unit.requires;
    journalAccess = lib.elem "systemd-journal" unit.serviceConfig.SupplementaryGroups;
    noTlsKeyAccess = !(lib.elem "nginx" unit.serviceConfig.SupplementaryGroups);
    logAccess = lib.elem "otel-logs" unit.serviceConfig.SupplementaryGroups
      && lib.any (lib.hasInfix "d:g:otel-logs:r-x") cfg.systemd.tmpfiles.rules;
    metrics = lib.attrNames settings.receivers.hostmetrics.scrapers == [ "cpu" "disk" "filesystem" "load" "memory" "network" "processes" ];
    bothFilesystems = settings.receivers.hostmetrics.scrapers.filesystem.include_mount_points.mount_points == [ "/" "/mnt/gemini" ];
    noDebug = settings.receivers.journald.priority == "info";
    noFeedback = lib.hasInfix "maple.service" (builtins.head settings.receivers.journald.operators).expr
      && lib.hasInfix "opentelemetry-collector.service" (builtins.head settings.receivers.journald.operators).expr;
    journalCursor = settings.receivers.journald.storage == "file_storage" && settings.receivers.journald.start_at == "end";
    logCursors = lib.all (r: r.storage == "file_storage" && r.start_at == "end") [
      settings.receivers."filelog/nginx-access" settings.receivers."filelog/nginx-error"
    ];
    boundedMemory = unit.serviceConfig.MemoryMax == "512M" && settings.processors.memory_limiter.limit_mib == 384;
    firstProcessor = lib.all (pipeline: builtins.head pipeline.processors == "memory_limiter") (lib.attrValues settings.service.pipelines);
    servicesPerSource = lib.all (name: settings.processors.${name}.attributes != [ ]) [
      "resource/host" "resource/journal" "resource/nginx-access" "resource/nginx-error"
    ];
    tracingModule = lib.any (module: module.pname == "otel") cfg.services.nginx.additionalModules;
    loopbackTraceReceiver = settings.receivers.otlp.protocols.grpc.endpoint == "127.0.0.1:4317"
      && !(lib.elem 4317 cfg.networking.firewall.allowedTCPPorts);
    modestSampling = lib.hasInfix "0.1% on;" cfg.services.nginx.commonHttpConfig
      && lib.hasInfix "otel_trace_context inject;" cfg.services.nginx.commonHttpConfig;
    noNginxDependency = !(lib.elem "opentelemetry-collector.service" cfg.systemd.services.nginx.requires)
      && !(lib.elem "opentelemetry-collector.service" cfg.systemd.services.nginx.after);
    traceSanitizer = lib.elem "transform/nginx" settings.service.pipelines.traces.processors;
    executorReceiver = settings.receivers."otlp/executor".protocols.http.endpoint == "172.17.0.1:4319"
      && !(settings.receivers."otlp/executor".protocols ? grpc);
    executorSignals = lib.all (signal:
      let pipeline = settings.service.pipelines."${signal}/executor";
      in pipeline.receivers == [ "otlp/executor" ]
        && pipeline.processors == [ "memory_limiter" "resource/executor" "batch" ]
        && pipeline.exporters == [ "otlphttp/maple" ]
    ) [ "traces" "logs" "metrics" ];
    executorIdentity = lib.elem { key = "deployment.environment.name"; value = "homelab"; action = "upsert"; }
      settings.processors."resource/executor".attributes
      && !(lib.any (attribute: attribute.key == "service.name") settings.processors."resource/executor".attributes);
    executorEnvironment = let container = cfg.virtualisation.oci-containers.containers.executor;
      in container.environment.OTEL_EXPORTER_OTLP_ENDPOINT == "http://172.17.0.1:4319"
        && container.environment.EXECUTOR_ENVIRONMENT == "homelab"
        && lib.hasSuffix ":${container.environment.EXECUTOR_BUILD_VERSION}" container.image
        && !(container.environment ? OTEL_EXPORTER_OTLP_HEADERS)
        && !(container.environment ? OTEL_EXPORTER_OTLP_METRICS_PROTOCOL);
    executorIngressGuard = lib.elem "executor-otlp-ingress.service" unit.requires
      && lib.elem "executor-otlp-ingress.service" unit.after
      && lib.elem "docker.service" cfg.systemd.services.executor-otlp-ingress.after
      && lib.hasInfix "/bin/nft -f" cfg.systemd.services.executor-otlp-ingress.script
      && lib.hasInfix "delete table inet executor_otlp" cfg.systemd.services.executor-otlp-ingress.preStop;
    rotatedLogs = lib.elem "/var/log/nginx/*.log" cfg.services.logrotate.settings.nginx.files;
    noQueryStringInAccessLog = !(lib.hasInfix "$request_uri" cfg.services.nginx.commonHttpConfig)
      && lib.hasInfix ''"path":"$uri"'' cfg.services.nginx.commonHttpConfig;
    t3codeReceiver = settings.receivers."otlp/t3code".protocols.http.endpoint == "127.0.0.1:4320"
      && !(settings.receivers."otlp/t3code".protocols ? grpc)
      && !(lib.elem 4320 cfg.networking.firewall.allowedTCPPorts);
    t3codeSignals = lib.all (signal:
      let pipeline = settings.service.pipelines."${signal}/t3code";
      in pipeline.receivers == [ "otlp/t3code" ]
        && pipeline.processors == [ "memory_limiter" "resource/t3code" "batch" ]
        && pipeline.exporters == [ "otlphttp/maple" ]
    ) [ "traces" "logs" "metrics" ];
    t3codeIdentity = lib.elem { key = "service.namespace"; value = "t3code"; action = "upsert"; }
      settings.processors."resource/t3code".attributes
      && lib.elem { key = "deployment.environment.name"; value = "homelab"; action = "upsert"; }
        settings.processors."resource/t3code".attributes
      && !(lib.any (attribute: attribute.key == "service.name") settings.processors."resource/t3code".attributes);
    t3codeEnvironment = let env = cfg.systemd.services.t3code.environment;
      in env.T3CODE_OTLP_TRACES_URL == "http://127.0.0.1:4320/v1/traces"
        && env.T3CODE_OTLP_METRICS_URL == "http://127.0.0.1:4320/v1/metrics"
        && env.T3CODE_OTLP_LOGS_URL == "http://127.0.0.1:4320/v1/logs"
        && !(env ? OTEL_EXPORTER_OTLP_ENDPOINT)
        && !(env ? T3CODE_OTLP_HEADERS);
    t3codeSessionEnvironment = let env = cfg.environment.sessionVariables;
      in env.T3CODE_OTLP_TRACES_URL == "http://127.0.0.1:4320/v1/traces"
        && env.T3CODE_OTLP_METRICS_URL == "http://127.0.0.1:4320/v1/metrics"
        && env.T3CODE_OTLP_LOGS_URL == "http://127.0.0.1:4320/v1/logs"
        && !(env ? OTEL_EXPORTER_OTLP_ENDPOINT);
    noT3codeCollectorDependency = !(lib.elem "opentelemetry-collector.service" cfg.systemd.services.t3code.requires)
      && !(lib.elem "opentelemetry-collector.service" cfg.systemd.services.t3code.after);
    remoteNixosHosts = lib.all (host:
      let
        hcfg = flake.nixosConfigurations.${host}.config;
        hcol = hcfg.services.opentelemetry-collector;
        hs = hcol.settings;
        hunit = hcfg.systemd.services.opentelemetry-collector;
        hvars = hcfg.environment.sessionVariables;
      in hcol.enable
        && hcol.package.pname == "otelcol-contrib"
        && hs.receivers."otlp/local".protocols.http.endpoint == "127.0.0.1:4318"
        && hs.receivers."otlp/local".protocols.grpc.endpoint == "127.0.0.1:4317"
        && !(lib.elem 4317 hcfg.networking.firewall.allowedTCPPorts)
        && !(lib.elem 4318 hcfg.networking.firewall.allowedTCPPorts)
        && hs.exporters."otlphttp/maple".endpoint == "https://maple.jordangarrison.dev"
        && hs.exporters."otlphttp/maple".headers."x-maple-ingest-key" == "\${env:MAPLE_INGEST_KEY}"
        && hunit.unitConfig.ConditionPathExists == "/var/lib/maple-secrets/ingest-key"
        && hunit.serviceConfig.LoadCredential == [ "ingest-key:/var/lib/maple-secrets/ingest-key" ]
        && lib.all (signal:
          let p = hs.service.pipelines."${signal}/otlp";
          in p.receivers == [ "otlp/local" ]
            && p.processors == [ "memory_limiter" "resource/otlp" "batch" ]
            && p.exporters == [ "otlphttp/maple" ]
        ) [ "traces" "logs" "metrics" ]
        && hs.service.pipelines ? metrics
        && hs.service.pipelines ? "logs/journal"
        && hvars.T3CODE_OTLP_TRACES_URL == "http://127.0.0.1:4318/v1/traces"
        && hvars.T3CODE_OTLP_METRICS_URL == "http://127.0.0.1:4318/v1/metrics"
        && hvars.T3CODE_OTLP_LOGS_URL == "http://127.0.0.1:4318/v1/logs"
        && !(hvars ? OTEL_EXPORTER_OTLP_ENDPOINT)
    ) [ "opportunity" "discovery" ];
    darwinHostCollector = let
      dcfg = flake.darwinConfigurations.H952L3DPHH.config;
      agent = dcfg.launchd.user.agents.opentelemetry-collector.serviceConfig;
      dvars = dcfg.environment.variables;
    in agent.RunAtLoad
      && agent.KeepAlive.PathState == { "/Users/jordan.garrison/.config/maple/ingest-key" = true; }
      && dvars.T3CODE_OTLP_TRACES_URL == "http://127.0.0.1:4318/v1/traces"
      && dvars.T3CODE_OTLP_METRICS_URL == "http://127.0.0.1:4318/v1/metrics"
      && dvars.T3CODE_OTLP_LOGS_URL == "http://127.0.0.1:4318/v1/logs"
      && !(dvars ? OTEL_EXPORTER_OTLP_ENDPOINT);
    darwinT3codeGuiEnvironment = let
      agent = flake.darwinConfigurations.H952L3DPHH.config.launchd.user.agents.t3code-telemetry-environment.serviceConfig;
    in agent.RunAtLoad
      && lib.all (signal: lib.any (lib.hasInfix
        "/bin/launchctl setenv T3CODE_OTLP_${lib.toUpper signal}_URL http://127.0.0.1:4318/v1/${signal}"
      ) agent.ProgramArguments) [ "traces" "metrics" "logs" ];
    otherHostsUnchanged = lib.all (host: !flake.nixosConfigurations.${host}.config.services.opentelemetry-collector.enable) [
      "voyager" "voyager-installer"
    ];
  };
in
assert lib.assertMsg (lib.all (x: x) (lib.attrValues results))
  "Collector module checks failed: ${lib.concatStringsSep ", " (lib.attrNames (lib.filterAttrs (_: result: !result) results))}";
results
