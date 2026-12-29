# Network boundary for a NixOS machine. Three zones:
#
#   loopback  Always trusted.
#   tailnet   The Tailscale interface is trusted. Tailscale ACLs decide who is
#             on the tailnet; a service that needs more adds its own login or
#             an nginx allow list. A list of ports here would break Tailscale's
#             own peer API (Taildrop, exit-node DNS), which uses a port that
#             tailscaled picks at run time.
#   other     Home LAN, Wi-Fi and Docker bridges: closed by default. A feature
#             opens a port only when a device that is not on the tailnet needs
#             it, and says why next to the port.
#
# Forwarding (the exit node, containers) is not filtered here. Docker-published
# ports also skip this filter, because Docker forwards them with its own rules.
# Publish container ports on 127.0.0.1 only.
#
# tests/remote-access-policy.nix and tests/firewall-runtime.nix guard this.
# First activation on endeavour: docs/runbooks/firewall.md.
{
  features.firewall.nixos = { config, ... }: {
    networking.firewall = {
      enable = true;
      trustedInterfaces = [ config.services.tailscale.interfaceName ];
    };

    # Direct WireGuard paths between peers instead of DERP relays.
    services.tailscale.openFirewall = true;
  };
}
