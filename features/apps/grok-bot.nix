{ inputs, ... }: {
  features.grok-bot.home = { pkgs, ... }: {
    # On macOS this keeps the upstream signature and notarization ticket.
    home.packages = [ inputs.grok-bot.packages.${pkgs.stdenv.hostPlatform.system}.default ];
  };
}
