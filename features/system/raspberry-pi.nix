# Base headless NixOS module for Raspberry Pi 3 and 4 (aarch64-linux).
# Uses the mainline nixpkgs kernel (cached on cache.nixos.org) and extlinux
# so SD images build quickly and deploy-rs switches cleanly.
{
  features.raspberry-pi.nixos = { lib, pkgs, ... }: {
    nixpkgs.hostPlatform = lib.mkDefault "aarch64-linux";

    boot.loader = {
      grub.enable = lib.mkDefault false;
      generic-extlinux-compatible.enable = lib.mkDefault true;
    };

    # Matches nixpkgs sd-image.nix labels so runtime deploy-rs switches
    # do not require a separate hardware-configuration.nix.
    fileSystems = {
      "/" = lib.mkDefault {
        device = "/dev/disk/by-label/NIXOS_SD";
        fsType = "ext4";
      };
      "/boot/firmware" = lib.mkDefault {
        device = "/dev/disk/by-label/FIRMWARE";
        fsType = "vfat";
        options = [
          "nofail"
          "noauto"
        ];
      };
    };

    # Broadcom Wi-Fi / Bluetooth firmware for Raspberry Pi 3 and 4.
    hardware.enableRedistributableFirmware = true;

    # Unlock US 5 GHz Wi-Fi channels on brcmfmac (avoids chansec -52 errors).
    boot.kernelParams = [ "cfg80211.ieee80211_regdom=US" ];

    # Networking: Ethernet DHCP + Wi-Fi via NetworkManager, mDNS (.local), Tailscale.
    networking.networkmanager = {
      enable = true;
      wifi = {
        powersave = false;
        scanRandMacAddress = false;
      };
    };

    services.avahi = {
      enable = true;
      nssmdns4 = true;
      openFirewall = true;
      settings.publish = {
        disable-publishing = false;
        publish-addresses = true;
      };
    };

    services.tailscale.enable = true;

    services.openssh = {
      enable = true;
      settings = {
        PasswordAuthentication = false;
        KbdInteractiveAuthentication = false;
        PermitRootLogin = "no";
      };
    };

    networking.firewall = {
      enable = true;
      allowedTCPPorts = [ 22 ];
      trustedInterfaces = [ "tailscale0" ];
    };

    # Headless operator account (no desktop apps or Home Manager overhead).
    users.users.jordangarrison = {
      isNormalUser = true;
      description = "Jordan Garrison";
      extraGroups = [
        "wheel"
        "networkmanager"
      ];
      openssh.authorizedKeys.keys = import ../../users/jordangarrison/ssh-keys.nix;
    };

    security.sudo.extraRules = [
      {
        users = [ "jordangarrison" ];
        commands = [
          {
            command = "ALL";
            options = [ "NOPASSWD" ];
          }
        ];
      }
    ];

    # Protect SD card space/wear and help low-RAM boards (Pi 3).
    zramSwap.enable = true;
    services.journald.settings.Journal.SystemMaxUse = "100M";

    nix = {
      settings.experimental-features = [
        "nix-command"
        "flakes"
      ];
      gc = {
        automatic = true;
        dates = "weekly";
        options = "--delete-older-than 14d";
      };
      optimise.automatic = true;
    };

    time.timeZone = "America/Chicago";
    i18n.defaultLocale = "en_US.UTF-8";

    environment.systemPackages = with pkgs; [
      vim
      git
      curl
      htop
      tmux
    ];

    system.stateVersion = lib.mkDefault "25.05";
  };
}
