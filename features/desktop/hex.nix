{
  features.hex = {
    homeLinux = {
      imports = [ ../../modules/home/hex ];
      userApps.hex.enable = true;
    };
    homeDarwin = { pkgs, ... }: {
      # Keep the upstream signature for Microphone and Accessibility grants.
      # copyApps installs the bundle; see packages/hex-bin/README.md.
      home.packages = [ (pkgs.callPackage ../../packages/hex-bin { }) ];
    };
  };
}
