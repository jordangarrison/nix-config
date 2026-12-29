{
  features.namespace.home = { pkgs, ... }: {
    home.packages = [ pkgs.namespace-cli ]; # nsc/ns CLIs for Namespace (namespace.so)
  };
}
