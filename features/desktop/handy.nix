# Handy: push-to-talk speech-to-text. Hex replaces it; do not list both, since
# Hex holds the microphone while idle.
{
  features.handy = {
    home = { pkgs, ... }: { home.packages = [ pkgs.llm-agents.handy ]; };

    homeLinux = { pkgs, ... }: {
      # Handy needs a native Wayland typing tool; its Enigo/X11 fallback
      # cannot reliably type into Niri clients and can also prevent copying.
      home.packages = [ pkgs.wtype ];

      # Handy daemon: keep a running instance so the compositor's
      # `handy --toggle-transcription` bind hits something. Pinning ExecStart to
      # the store path means home-manager restarts the unit on package bumps.
      systemd.user.services.handy = {
        Unit = {
          Description = "Handy - push-to-talk speech-to-text";
          PartOf = [ "graphical-session.target" ];
          After = [ "graphical-session.target" ];
        };
        Service = {
          ExecStart = "${pkgs.llm-agents.handy}/bin/handy --start-hidden";
          Restart = "on-failure";
          RestartSec = 3;
        };
        Install.WantedBy = [ "graphical-session.target" ];
      };
    };
  };
}
