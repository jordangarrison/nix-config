# Endeavour's host telemetry collector: builds on the shared host-telemetry
# module with local Maple wiring, /mnt/gemini metrics, blocky journal filtering,
# and nginx access/error filelogs.
{ config, ... }:
let inherit (config) features; in {
  features.otel-collector.includes = [ features.host-telemetry ];

  features.otel-collector.nixos = { config, ... }:
    let
      resource = name: {
        attributes = [
          { key = "host.name"; value = config.networking.hostName; action = "upsert"; }
          { key = "service.name"; value = name; action = "upsert"; }
        ];
      };
    in
    {
      services.hostTelemetry = {
        # Endeavour keeps Maple on 127.0.0.1:4318, nginx gRPC on 4317, Executor on
        # 172.17.0.1:4319, and T3 Code on 127.0.0.1:4320.
        otlp.enable = false;
        hostmetrics.mountPoints = [ "/" "/mnt/gemini" ];
        # Avoid ingest/export feedback loops and duplicate nginx error logs.
        # Drop routine DNS and session lifecycle messages, never warnings or SSH auth logs.
        journald.filterExpr = ''body["_SYSTEMD_UNIT"] in ["opentelemetry-collector.service", "maple.service", "nginx.service"] or (body["PRIORITY"] == "6" and (body["_SYSTEMD_UNIT"] == "blocky.service" or body["_SYSTEMD_UNIT"] == "systemd-logind.service" or (body["_SYSTEMD_UNIT"] == "init.scope" and body["UNIT"] != nil and body["UNIT"] matches "^session-[0-9]+[.]scope$")))'';
        maple = {
          endpoint = "http://127.0.0.1:4318";
          localService = true;
        };
      };

      services.opentelemetry-collector.settings = {
        receivers = {
          "filelog/nginx-access" = {
            include = [ "/var/log/nginx/access.log" ];
            start_at = "end";
            storage = "file_storage";
            include_file_path = true;
            retry_on_failure.enabled = true;
            operators = [{
              type = "json_parser";
              timestamp = { parse_from = "attributes.time"; layout_type = "gotime"; layout = "2006-01-02T15:04:05Z07:00"; };
            } {
              # Keep local access logs and export failures, not successful telemetry about telemetry.
              type = "filter";
              expr = ''attributes.host == "maple.jordangarrison.dev" and attributes.path in ["/v1/logs", "/v1/metrics", "/v1/traces"] and attributes.status >= 200 and attributes.status < 300'';
            }];
          };
          "filelog/nginx-error" = {
            include = [ "/var/log/nginx/error.log" ];
            start_at = "end";
            storage = "file_storage";
            include_file_path = true;
            retry_on_failure.enabled = true;
            operators = [{
              type = "regex_parser";
              regex = ''^(?P<time>\d{4}/\d{2}/\d{2} \d{2}:\d{2}:\d{2}) \[(?P<severity>\w+)\] (?P<pid>\d+)#(?P<tid>\d+): (?P<message>.*)$'';
              timestamp = { parse_from = "attributes.time"; layout = "%Y/%m/%d %H:%M:%S"; location = config.time.timeZone; };
              severity = { parse_from = "attributes.severity"; };
            }];
          };
        };
        processors = {
          "resource/nginx-access" = resource "nginx-access";
          "resource/nginx-error" = resource "nginx-error";
        };
        service.pipelines = {
          "logs/nginx-access" = { receivers = [ "filelog/nginx-access" ]; processors = [ "memory_limiter" "resource/nginx-access" "batch" ]; exporters = [ "otlphttp/maple" ]; };
          "logs/nginx-error" = { receivers = [ "filelog/nginx-error" ]; processors = [ "memory_limiter" "resource/nginx-error" "batch" ]; exporters = [ "otlphttp/maple" ]; };
        };
      };

      systemd.services.opentelemetry-collector.serviceConfig.SupplementaryGroups = [
        "otel-logs" # systemd-journal is supplied by nixpkgs
      ];

      # Log read access only: joining nginx's group would also grant access to TLS keys.
      users.groups.otel-logs = { };
      systemd.tmpfiles.rules = [
        "d /var/log/nginx 0750 nginx nginx - -"
        "a+ /var/log/nginx - - - - g:otel-logs:r-x,d:g:otel-logs:r-x"
        "a+ /var/log/nginx/*.log - - - - g:otel-logs:r--"
      ];
      services.nginx = {
        # nixpkgs defaults: access log under the nginx prefix (/var/spool/nginx),
        # errors to stderr. Declare stable, rotated paths for filelog instead.
        logError = "/var/log/nginx/error.log warn";
        commonHttpConfig = ''
          log_format otel_json escape=json '{"time":"$time_iso8601","host":"$host",'
            '"method":"$request_method","path":"$uri","status":$status,'
            '"bytes_sent":$bytes_sent,"request_time":$request_time}';
          access_log /var/log/nginx/access.log otel_json;
        '';
      };
      # nixpkgs already rotates /var/log/nginx/*.log and reopens nginx's descriptors.
    };
}
