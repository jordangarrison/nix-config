# Virtual machines with libvirt and virt-manager.
{
  features.virtualization.nixos = { pkgs, ... }: {
    programs.virt-manager.enable = true;

    virtualisation.libvirtd = {
      enable = true;
      qemu = {
        # Enable TPM emulation (useful for Windows 11 VMs)
        swtpm.enable = true;
        # Run as unprivileged user
        runAsRoot = false;
      };
      # Configure networking for VMs
      # This ensures the default libvirt network is available
      onBoot = "start";
      onShutdown = "shutdown";
    };
    users.groups.libvirtd.members = [ "jordangarrison" ];

    # Better USB device support in VMs
    virtualisation.spiceUSBRedirection.enable = true;

    # Libvirt access
    security.polkit.enable = true;

    environment.systemPackages = with pkgs; [
      virt-viewer    # Simple remote display client
      qemu          # QEMU emulator
      OVMF          # UEFI firmware for virtual machines
    ];
  };
}
