{
  overlays = [
    # TODO: Remove this overlay when nixpkgs updates tea to >= 0.12.0
    # 0.12.0 fixes the default login fallback prompt (gitea/tea#839)
    (final: prev: {
      tea = prev.tea.overrideAttrs (old: rec {
        version = "0.12.0";
        src = prev.fetchFromGitea {
          domain = "gitea.com";
          owner = "gitea";
          repo = "tea";
          rev = "v${version}";
          sha256 = "sha256-yaktVULY9eGRyWVqbwjZSo5d9DhHJMycfdEwZgxaLnw=";
        };
        vendorHash = "sha256-u4GTrdxmsfxC8s0LwQbsbky/zk1pW5VNSp4+7ZCIxzY=";
        ldflags = [
          "-X code.gitea.io/tea/cmd.Version=${version}"
        ];
        # Config test fails in nix sandbox (can't create config file)
        doCheck = false;
      });
    })
  ];

  # Forgejo CLI.
  features.tea.home = { config, lib, pkgs, ... }: let
    login = "endeavour";
    # Read at activation time, so the token never enters the Nix store.
    tokenFile = "${config.home.homeDirectory}/.config/tea/endeavour-token";
    configFile = (pkgs.formats.yaml { }).generate "tea-config.yml" {
      logins = [{
        name = login;
        url = "https://forgejo.jordangarrison.dev";
        user = "jordangarrison";
        default = true;
        ssh_host = "forgejo.jordangarrison.dev";
        ssh_key = "~/.ssh/id_ed25519";
        ssh_agent = true;
      }];
      preferences = {
        editor = false;
        flag_defaults.remote = "";
      };
    };
  in {
    home.packages = [ pkgs.tea ];

    # A copy, not a link: the token is added to it.
    home.activation.teaConfig = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
      config_dir="${config.xdg.configHome}/tea"
      mkdir -p "$config_dir"
      cp --no-preserve=mode ${configFile} "$config_dir/config.yml"
      chmod 600 "$config_dir/config.yml"
      if [ -f "${tokenFile}" ]; then
        token=$(cat "${tokenFile}")
        ${pkgs.yq-go}/bin/yq -i '(.logins[] | select(.name == "${login}")).token = "'"$token"'"' "$config_dir/config.yml"
      else
        echo "Warning: tea tokenFile ${tokenFile} not found for login '${login}'" >&2
      fi
    '';
  };
}
