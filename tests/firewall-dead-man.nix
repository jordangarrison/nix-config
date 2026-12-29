{ pkgs }:

# The dead-man timer in docs/runbooks/firewall.md: a firewall that locks
# everybody out is undone by the timer, with no login. Same commands, but a
# shorter delay.
pkgs.testers.runNixOSTest {
  name = "firewall-dead-man";

  nodes.server = { lib, ... }: {
    services.openssh.enable = true;
    networking.firewall.enable = false;
    specialisation.locked.configuration = {
      networking.firewall.enable = lib.mkForce true;
      services.openssh.openFirewall = false;
    };
  };
  nodes.client.environment.systemPackages = [ pkgs.netcat-openbsd ];

  testScript = ''
    from datetime import timedelta

    start_all()
    server.wait_for_unit("sshd.service")
    client.wait_until_succeeds("nc -z -w 2 server 22")

    server.succeed(
        "PREV=$(readlink -f /run/current-system); "
        'systemd-run --unit=fw-deadman --on-active=45s "$PREV/bin/switch-to-configuration" test; '
        '"$PREV/specialisation/locked/bin/switch-to-configuration" test'
    )
    server.succeed("systemctl is-active fw-deadman.timer")
    # switch-to-configuration can return just before the rules are complete.
    server.wait_for_unit("firewall.service")
    client.fail("nc -z -w 2 server 22")

    client.wait_until_succeeds("nc -z -w 2 server 22", timeout=timedelta(minutes=3))
    server.fail("systemctl is-active firewall.service")
  '';
}
