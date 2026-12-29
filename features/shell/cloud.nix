# AWS, Kubernetes, containers, and infrastructure as code.
{ inputs, ... }: {
  features.shell.home = { pkgs, ... }: let
    inherit (pkgs.stdenv.hostPlatform) system;
  in {
    home.packages = with pkgs; [
      # AWS
      awscli2
      amazon-ecr-credential-helper
      inputs.aws-tools.packages.${system}.default
      inputs.aws-use-sso.packages.${system}.default

      # Kubernetes and containers
      k9s
      kubectl
      kubernetes-helm-wrapped
      kustomize
      ksn # kubectl namespace switcher
      lazydocker
      nixpacks

      # Terraform
      tenv
      terraform-ls
      # terraform-docs # temporarily disabled due to build failure
    ];

    home.shellAliases = {
      k = "kubectl";
      kubeconfig = "$EDITOR ~/.kube/config";
      awsconfig = "$EDITOR ~/.aws/config";
    };
  };

  features.shell.homeLinux = { pkgs, ... }: {
    home.packages = [
      pkgs.aws-sso-cli
      inputs.hubctl.packages.${pkgs.stdenv.hostPlatform.system}.default
    ];
  };
}
