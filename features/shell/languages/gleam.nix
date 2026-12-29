{
  features.shell.home = { pkgs, ... }: {
    home.packages = with pkgs; [
      gleam
      beamPackages.erlang
      rebar3
    ];
  };
}
