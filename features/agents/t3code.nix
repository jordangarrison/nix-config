{
  features.t3code.home = { pkgs, ... }: {
    # Keep the CLI and desktop on the same release as the other hosts.
    # Update through Nix. Do not also install the Homebrew cask.
    home.packages = [
      pkgs.llm-agents.t3code
      pkgs.llm-agents.t3code-desktop
    ];
  };
}
