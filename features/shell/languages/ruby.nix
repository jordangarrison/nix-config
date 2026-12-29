{
  # Ruby and Rails development. No machine lists this now.
  features.ruby.home = { pkgs, ... }: {
    home.packages = with pkgs; [
      ruby
      rails-new
      rubyfmt
      ruby-lsp
      rubyPackages.pry
      rubyPackages.rails
      rubyPackages.solargraph
    ];
  };
}
