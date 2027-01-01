{
  # Small desktop tools that come with the shell on every Linux machine.
  features.shell.homeLinux = { pkgs, ... }: {
    home.packages = with pkgs; [
      # Unstable's BibleTime does not build with Qt 6.12. Go back to
      # `bibletime` when unstable has NixOS/nixpkgs#602235.
      stable.bibletime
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
