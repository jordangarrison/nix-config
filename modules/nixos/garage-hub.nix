{ inputs, pkgs, ... }:

let
  host = "hub.garrisonsbygrace.com";
  listenAddress = "127.0.0.1";
  port = 3020;
  secretsDir = "/var/lib/garage-hub/secrets";
  environmentFile = "${secretsDir}/hub.env";
in
{
  services.garage-hub = {
    enable = true;
    package = inputs.garage.packages.${pkgs.stdenv.hostPlatform.system}.hub;
    host = listenAddress;
    inherit port environmentFile;
    demoMode = false;
    openFirewall = false;
  };

  # Generate the encryption key once. Add OAuth credentials to hub.env
  # without replacing the key; back it up with the Hub database.
  systemd.services.garage-hub-secrets = {
    description = "Generate Garage Hub secrets";
    path = [ pkgs.coreutils pkgs.openssl ];
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
      User = "garage-hub";
      Group = "garage-hub";
      StateDirectory = "garage-hub";
      StateDirectoryMode = "0700";
      UMask = "0077";
    };
    script = ''
      install -d -m 0700 ${secretsDir}
      if [ ! -e ${environmentFile} ] && [ ! -L ${environmentFile} ]; then
        tmp=$(mktemp ${secretsDir}/hub.env.XXXXXX)
        trap 'rm -f -- "$tmp"' EXIT
        key=$(openssl rand -base64 32)
        printf 'ENCRYPTION_KEY=%s\nGOOGLE_REDIRECT_URL=https://${host}/api/auth/google/callback\n' \
          "$key" > "$tmp"
        # Publish the complete file atomically without replacing an existing file.
        ln -T -- "$tmp" ${environmentFile}
      fi
    '';
  };

  systemd.services.garage-hub = {
    wants = [ "garage-hub-secrets.service" ];
    after = [ "garage-hub-secrets.service" ];
  };

  security.acme.certs.${host} = {
    group = "nginx";
    dnsResolver = "1.1.1.1:53";
  };

  services.nginx.virtualHosts.${host} = {
    forceSSL = true;
    useACMEHost = host;
    locations."/" = {
      proxyPass = "http://${listenAddress}:${toString port}";
      # /rpc uses WebSockets for live sync.
      proxyWebsockets = true;
      extraConfig = ''
        allow 127.0.0.1;
        allow ::1;
        allow 192.168.68.0/22;
        allow 100.64.0.0/10;
        allow fd7a:115c:a1e0::/48;
        deny all;
      '';
    };
  };
}
