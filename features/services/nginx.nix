{
  features.nginx.nixos = {
    # Home LAN without Tailscale. Garage Hub allows LAN clients.
    # Decide in review: delete this line to make nginx tailnet-only.
    networking.firewall.allowedTCPPorts = [ 80 443 ];

    services.nginx = {
      enable = true;
      recommendedProxySettings = true;
      recommendedTlsSettings = true;
      recommendedOptimisation = true;
      recommendedGzipSettings = true;
    };

    security.acme = {
      acceptTerms = true;
      defaults = {
        email = "jordan@jordangarrison.dev";
        dnsProvider = "cloudflare";
        # Bypass the Tailscale/local caching resolver for transient ACME TXT
        # challenges; stale NXDOMAIN responses can otherwise block renewals.
        dnsResolver = "1.1.1.1:53";
        environmentFile = "/var/lib/acme-secrets/cloudflare-env";
      };
    };
  };
}
