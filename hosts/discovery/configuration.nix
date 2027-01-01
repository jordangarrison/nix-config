# AMD desktop with GNOME.
{ config, inputs, ... }: {
  hosts.nixos.discovery = {
    owner = "jordangarrison";
    features = with config.features; [
      workstation
      deploy-target host-telemetry
      trilium-desktop hex
    ];

    # Small disk. Sync brings every machine's agent sessions here (11 GB by
    # January 2027), and Atuin cannot sync shell history without them. So
    # history stays local on this machine.
    home = { lib, ... }: {
      programs.atuin.settings = {
        auto_sync = false;
        threads.capture = lib.mkForce false;
      };
    };

    module = { ... }: {
      imports = [
        ./_hardware-configuration.nix
        inputs.nixos-hardware.nixosModules.common-cpu-amd
        inputs.nixos-hardware.nixosModules.common-pc-ssd
      ];

      # Bootloader.
      boot.loader.systemd-boot.enable = true;
      boot.loader.efi.canTouchEfiVariables = true;

      networking.hostName = "discovery"; # Define your hostname.

      services.hostTelemetry.t3code.enable = true;
      # networking.wireless.enable = true;  # Enables wireless support via wpa_supplicant.

      # Configure network proxy if necessary
      # networking.proxy.default = "http://user:password@proxy:port/";
      # networking.proxy.noProxy = "127.0.0.1,localhost,internal.domain";

      # Discovery-specific firewall configuration
      # GSConnect (KDE Connect for GNOME) firewall rules
      networking.firewall = rec {
        allowedTCPPortRanges = [{ from = 1714; to = 1764; }];
        allowedUDPPortRanges = allowedTCPPortRanges;
      };

      # This value determines the NixOS release from which the default
      # settings for stateful data, like file locations and database versions
      # on your system were taken. It‘s perfectly fine and recommended to leave
      # this value at the release version of the first install of this system.
      # Before changing this value read the documentation for this option
      # (e.g. man configuration.nix or on https://nixos.org/nixos/options.html).
      system.stateVersion = "25.05"; # Did you read the comment?
    };
  };
}
