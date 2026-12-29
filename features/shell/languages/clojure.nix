{
  features.shell.home = { pkgs, ... }: {
    home.packages = with pkgs; [
      clojure
      leiningen
      clojure-lsp
      clj-kondo
      cljfmt
      babashka
      jet
    ];
  };
}
