{
  features.google-cloud-sdk.home = { pkgs, ... }: {
    home.packages = [
      (pkgs.stable.google-cloud-sdk.withExtraComponents [
        pkgs.stable.google-cloud-sdk.components.gke-gcloud-auth-plugin
      ])
    ];
  };
}
