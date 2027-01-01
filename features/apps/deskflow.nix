{
  features.deskflow.nixos = { pkgs, ... }: {
    # Deskflow clients on the home LAN connect to this machine's keyboard and
    # mouse. Decide in review: delete this line to allow only tailnet clients.
    networking.firewall.allowedTCPPorts = [ 24800 ];

    users.users.jordangarrison.packages = [ pkgs.deskflow ];
  };
}
