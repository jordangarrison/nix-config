# nix eval --json --impure --expr 'import ./tests/remote-access-policy.nix { flake = builtins.getFlake (toString ./.); }'
#
# The firewall and keys-only SSH must never cut off Tailscale or SSH. These
# are the promises, per host. tests/firewall-runtime.nix proves the same
# rules on a running system.
{ flake }:
let
  inherit (flake.inputs.nixpkgs) lib;
  host = name: flake.nixosConfigurations.${name}.config;

  # Key comments in users/jordangarrison/ssh-keys.nix. "discovery-gh-cli" is
  # also endeavour's own key: deploy-rs logs in to every target with it.
  loginKeys = [
    "flosports" # work Mac
    "herdr-mobile" # phone
    "discovery-gh-cli" # endeavour
    "opportunity"
  ];

  # The base feature gives each of these hosts the same sshd.
  checkSsh = name:
    let
      ssh = (host name).services.openssh;
      keys = (host name).users.users.jordangarrison.openssh.authorizedKeys.keys;
      hasKey = comment: lib.any (lib.hasSuffix " ${comment}") keys;
    in {
      enabled = ssh.enable;
      keysOnly = !ssh.settings.PasswordAuthentication
        && !ssh.settings.KbdInteractiveAuthentication;
      noRootPassword = builtins.elem ssh.settings.PermitRootLogin [ "prohibit-password" "no" ];
      loginKeysPresent = lib.all hasKey loginKeys;
    };

  # A laptop keeps SSH on the tailnet only; the desktops also allow the LAN.
  sshOnLan = { endeavour = true; discovery = true; opportunity = false; };
  checkZones = name: lanSsh:
    let
      fw = (host name).networking.firewall;
      ts = (host name).services.tailscale;
    in {
      firewallOn = fw.enable;
      tailnetTrusted = builtins.elem ts.interfaceName fw.trustedInterfaces;
      tailscaleDirectPath = builtins.elem ts.port fw.allowedUDPPorts;
      # Strict reverse-path filtering drops tailnet and exit-node traffic.
      reversePathLoose = fw.checkReversePath == "loose";
      forwardingNotFiltered = !fw.filterForward;
      sshOnLanAsIntended = builtins.elem 22 fw.allowedTCPPorts == lanSsh;
    };

  endeavour = host "endeavour";
  results = {
    ssh = lib.genAttrs [ "endeavour" "discovery" "opportunity" "voyager" ] checkSsh;
    zones = lib.mapAttrs checkZones sshOnLan;
    endeavour = {
      exitNode = {
        advertised = builtins.elem "--advertise-exit-node" endeavour.services.tailscale.extraSetFlags;
        routingFeatures = builtins.elem endeavour.services.tailscale.useRoutingFeatures [ "server" "both" ];
        ipv4Forwarding = endeavour.boot.kernel.sysctl."net.ipv4.conf.all.forwarding" == true;
        ipv6Forwarding = endeavour.boot.kernel.sysctl."net.ipv6.conf.all.forwarding" == true;
      };
      # Executor must keep nginx and the OTLP receiver even if the LAN loses 443.
      executor.bridgePorts = lib.sort lib.lessThan
        endeavour.networking.firewall.interfaces.br-executor.allowedTCPPorts == [ 443 4319 ];
    };
  };
  failed = lib.concatLists (lib.mapAttrsToList (area: hosts:
    lib.concatLists (lib.mapAttrsToList (name: checks:
      map (check: "${area}.${name}.${check}")
        (builtins.attrNames (lib.filterAttrs (_: ok: !ok) checks))) hosts)) results);
in
assert lib.assertMsg (failed == [ ]) "Remote access checks failed: ${toString failed}";
results
