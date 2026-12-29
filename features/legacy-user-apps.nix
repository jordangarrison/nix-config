# TEMPORARY: lets modules that still read the old `userApps` flags and special
# arguments work. Delete when nothing reads them.
{
  features.legacy-user-apps.home = { config, lib, ... }: {
    options.userApps = lib.mkOption {
      type = lib.types.attrsOf (lib.types.submodule { options.enable = lib.mkEnableOption "app"; });
      default = { };
    };
    config._module.args = {
      inherit (config) userApps;
      inherit (config.home) username homeDirectory;
      swapSuperAlt = false;
    };
  };
}
