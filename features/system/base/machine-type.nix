{
  # Machine type option - used by various modules for power management, suspend behavior, etc.
  features.base.nixos = { lib, ... }: {
    options.gbg-config.machine.type = lib.mkOption {
      type = lib.types.enum [ "laptop" "desktop" ];
      default = "desktop";
      description = "Machine type - affects power management, suspend behavior, etc.";
    };
  };
}
