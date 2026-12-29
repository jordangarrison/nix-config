# Primary workstation and home server.
{ config, inputs, ... }: {
  hosts.nixos.endeavour = {
    owner = "jordangarrison";
    features = with config.features; [
      workstation niri homelab
      deploy-target docker virtualization freerdp
      agent-desktop codex codiff freehand flosports aikido floai
      google-cloud-sdk azure-cli okta namespace
      chat media notes trilium-desktop hex deskflow tea yazi
    ];

    module = { config, lib, pkgs, ... }: {
      imports = [
        ./_hardware-configuration.nix
        inputs.alchemy-nix.nixosModules.default
        inputs.nixos-hardware.nixosModules.msi-b550-a-pro
        inputs.nixos-hardware.nixosModules.common-gpu-amd
      ];

      services.alchemy.enable = true;

      # Bootloader.
      boot.loader.systemd-boot.enable = true;
      boot.loader.efi.canTouchEfiVariables = true;

      # Build aarch64-linux SD images and deploy-rs closures for Raspberry Pis locally.
      boot.binfmt.emulatedSystems = [ "aarch64-linux" ];

      # Additional drives
      # ──────────────────────────────────────────────────────────────────
      # hubble - Seagate Backup Plus Drive (NTFS, 931.5G) - archives/backup
      fileSystems."/mnt/hubble" = {
        device = "/dev/disk/by-uuid/06FE60D3FE60BD15";
        fsType = "ntfs3";
        options = [
          "rw"
          "uid=1000"
          "gid=100"
          "dmask=022"
          "fmask=133"
          "nofail"
          "force" # volume has dirty flag from previous Windows use
        ];
      };

      # apollo - New NVMe SSD (1TB) - fast storage for VMs and data layers
      # TODO: Install drive, format as ext4, then uncomment and set UUID
      #   sudo mkfs.ext4 -L apollo /dev/nvmeXn1p1
      #   blkid /dev/nvmeXn1p1  # get UUID
      # fileSystems."/mnt/apollo" = {
      #   device = "/dev/disk/by-uuid/REPLACE-WITH-UUID";
      #   fsType = "ext4";
      #   options = [ "nofail" ];
      # };

      # gemini - Dedicated data drive (Samsung 860 EVO, 250 GB).
      # GPT/ext4 prepared with the owner's approval; no data migration here.
      fileSystems."/mnt/gemini" = {
        device = "/dev/disk/by-uuid/daefadb8-2bb3-4073-8fb8-d4820021506a";
        fsType = "ext4";
        options = [ "nofail" "x-systemd.device-timeout=5s" "nodev" "nosuid" ];
      };

      # Intel WiFi AX200 stability improvements
      # Disables problematic WiFi 6 features and power saving that cause disconnections
      boot.extraModprobeConfig = ''
        options iwlwifi 11n_disable=8 power_save=0 swcrypto=1
      '';

      networking.hostName = "endeavour"; # Define your hostname.
      # networking.wireless.enable = true;  # Enables wireless support via wpa_supplicant.

      # NetworkManager WiFi stability settings
      networking.networkmanager.wifi = {
        # Disable power saving on WiFi interfaces
        powersave = false;
        # Prefer 5GHz networks when available
        scanRandMacAddress = false;
      };

      # Configure network proxy if necessary
      # networking.proxy.default = "http://user:password@proxy:port/";
      # networking.proxy.noProxy = "127.0.0.1,localhost,internal.domain";

      # Endeavour-specific display manager settings
      services.displayManager.autoLogin.enable = false;

      # Enable remote desktop services
      services.xrdp = {
        enable = false;
        defaultWindowManager = "gnome-session";
      };

      services.gnome.gnome-remote-desktop.enable = lib.mkForce false;
      services.emacs.enable = lib.mkForce false;
      systemd.targets = {
        sleep.enable = false;
        suspend.enable = false;
        hibernate.enable = false;
        hybrid-sleep.enable = false;
      };

      # Enable Logitech Unifying Receiver (endeavour-specific hardware)
      hardware.logitech.wireless.enable = true;
      programs.solaar.enable = true;

      # Endeavour-specific system packages
      environment.systemPackages = with pkgs;
        [
          # Para Gnome
          shotwell

          # Windows virtualized
          # winboat # 2025-11-18 Currently broken
        ];

      services.t3code = {
        enable = true;
        user = "jordangarrison";
      };

      # Full access to the user's coding environment: tailnet + T3 pairing only.
      security.acme.certs."t3code.jordangarrison.dev".group = "nginx";
      services.nginx.virtualHosts."t3code.jordangarrison.dev" = {
        forceSSL = true;
        useACMEHost = "t3code.jordangarrison.dev";
        locations."/" = {
          proxyPass = "http://127.0.0.1:${toString config.services.t3code.port}";
          proxyWebsockets = true;
          extraConfig = ''
            allow 127.0.0.1;
            allow ::1;
            allow 100.64.0.0/10;
            allow fd7a:115c:a1e0::/48;
            deny all;
            proxy_read_timeout 3600s;
            proxy_send_timeout 3600s;
            proxy_buffering off;
          '';
        };
      };

      # Or disable the firewall altogether.
      networking.firewall.enable = false;

      # Tailscale exit node. "server" turns on IP forwarding; the set flag
      # advertises the node. Approve it once in the Tailscale admin console.
      services.tailscale = {
        useRoutingFeatures = "server";
        extraSetFlags = [ "--advertise-exit-node" ];
      };

      # This value determines the NixOS release from which the default
      # settings for stateful data, like file locations and database versions
      # on your system were taken. It's perfectly fine and recommended to leave
      # this value at the release version of the first install of this system.
      # Before changing this value read the documentation for this option
      # (e.g. man configuration.nix or on https://nixos.org/nixos/options.html).
      system.stateVersion = "25.05"; # Did you read the comment?
    };
  };
}
