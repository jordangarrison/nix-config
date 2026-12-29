{
  features.shell.home = { pkgs, ... }: {
    home.packages = with pkgs; [
      beamPackages.elixir
      elixir-ls
      beamPackages.erlang
      rebar3
    ];
  };
}
