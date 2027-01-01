{
  # Small desktop tools that come with the shell on every Linux machine.
  features.shell.homeLinux = { pkgs, ... }: {
    home.packages = with pkgs; [
      bibletime
      comixcursors
      ghostty
      pavucontrol
      remmina
      signal-cli # Signal CLI; Linux only, account linking is per host
      vial
      wally-cli
      xcb-util-cursor
      xclip
    ];
  };
}
