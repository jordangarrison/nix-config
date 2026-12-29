# nix eval --json --impure --expr 'import ./tests/hex-module.nix { flake = builtins.getFlake (toString ./.); }'
{ flake }:
let
  inherit (flake.inputs.nixpkgs) lib;
  enabled = (flake.inputs.home-manager.lib.homeManagerConfiguration {
    pkgs = flake.inputs.nixpkgs.legacyPackages.x86_64-linux;
    modules = [
      flake.features.hex.homeLinux
      {
        home.username = "developer";
        home.homeDirectory = "/home/developer";
        home.stateVersion = "25.05";
      }
    ];
  }).config;
  service = enabled.systemd.user.services.hex;
  home = name: flake.nixosConfigurations.${name}.config.home-manager.users.jordangarrison;
  results = {
    # Voyager is a desktop that does not list the feature.
    unlistedHasNoService = !((home "voyager").systemd.user.services ? hex);
    unlistedInstallsNoHex = !(lib.any (pkg: lib.getName pkg == lib.getName enabled.programs.hex.package)
      (home "voyager").home.packages);
    enabledInstallsHex = lib.elem enabled.programs.hex.package enabled.home.packages;
    pinnedRelease = enabled.programs.hex.package.version == "3.8.1";
    graphicalSessionOnly = service.Install.WantedBy == [ "graphical-session.target" ]
      && service.Unit.PartOf == [ "graphical-session.target" ]
      && service.Unit.After == [ "graphical-session.target" ];
    supervised = service.Service.Type == "notify"
      && service.Service.Restart == "on-failure";
    privateData = service.Service.UMask == "0077"
      && service.Service.Environment == [ "HEX_APPLICATION_SUPPORT_DIR=/home/developer/.local/share/hex" ];
    distinctShortcut = enabled.programs.hex.shortcut == "control+option+space"
      && enabled.programs.hex.settings.shortcut_mode == "toggle";
    noAutomaticModelDownload = !(enabled.systemd.user.services ? hex-model)
      && enabled.programs.hex.model == "parakeet_unified_en";
    enabledOnDesktops = lib.all (name:
      (home name).programs.hex.enable
      && (home name).programs.hex.autostart
      && (home name).systemd.user.services ? hex
      && !((home name).systemd.user.services ? hex-model)
      && lib.elem (home name).programs.hex.package (home name).home.packages
    ) [ "endeavour" "opportunity" "discovery" ];
    # Hex holds the mic while idle, so Handy is off where Hex is on.
    handyReplaced = lib.all (name:
      !((home name).systemd.user.services ? handy)
      && !(lib.any (pkg: lib.getName pkg == "handy") (home name).home.packages)
    ) [ "endeavour" "opportunity" ];
    niriDictationIsHex = lib.all (name:
      let
        binds = (home name).programs.niri.settings.binds;
        toggle = [ (lib.getExe (home name).programs.hex.package) "dictation" "toggle" ];
      in
      binds."Ctrl+Alt+Space".action.spawn == toggle
      && binds."Mod+Shift+D".action.spawn == toggle
      && binds."Mod+Ctrl+Alt+Shift+5".action.spawn == toggle
      && binds."Mod+Shift+V".action.spawn == [ (lib.getExe (home name).programs.hex.package) "paste-last" ]
    ) [ "endeavour" "opportunity" ];
    noWslModule = !(flake.homeConfigurations."jordangarrison@normandy".config.programs ? hex);
    darwinPackageKept = lib.any (pkg: (lib.getName pkg) == "hex-dictation")
      flake.darwinConfigurations.H952L3DPHH.config.home-manager.users."jordan.garrison".home.packages;
    noDarwinModule = !(flake.darwinConfigurations.H952L3DPHH.config.home-manager.users."jordan.garrison".programs ? hex);
  };
in
assert lib.assertMsg (lib.all (x: x) (builtins.attrValues results)) "Hex module checks failed";
results
