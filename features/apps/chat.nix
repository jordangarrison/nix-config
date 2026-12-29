{
  features.chat = {
    home = { pkgs, ... }: {
      home.packages = [ pkgs.stable.slack ];
    };

    homeLinux = { pkgs, ... }: {
      home.packages = [
        pkgs.discord
        (pkgs.symlinkJoin {
          name = "signal-desktop";
          paths = [ pkgs.signal-desktop ];
          buildInputs = [ pkgs.makeWrapper ];
          postBuild = ''
            wrapProgram $out/bin/signal-desktop \
              --add-flags "--password-store=gnome-libsecret"
          '';
        })
      ];
    };
  };
}
