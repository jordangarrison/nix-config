{ inputs, self, ... }: {
  flake = {
    packages.x86_64-linux.garage-hub = import ../packages/garage-hub {
      pkgs = inputs.nixpkgs.legacyPackages.x86_64-linux;
      hub = inputs.garage.packages.x86_64-linux.hub;
    };
    packages.x86_64-linux.deploy-rs = inputs.deploy-rs.packages.x86_64-linux.default;
    packages.x86_64-linux.deploy-always-on =
      let
        pkgs = inputs.nixpkgs.legacyPackages.x86_64-linux;
        mkScript = pkgs.callPackage ../lib/mkScript.nix { };
      in mkScript {
        name = "deploy-always-on";
        script = ../packages/deploy-always-on/deploy-always-on.sh;
        deps = [ self.packages.x86_64-linux.deploy-rs ]
          ++ (with pkgs; [ bash coreutils jq nix openssh util-linux ]);
        description = "Build, test, and confirm deployment of the always-on NixOS fleet";
      };
    packages.x86_64-linux.deploy-always-on-hc =
      let
        pkgs = inputs.nixpkgs.legacyPackages.x86_64-linux;
        mkScript = pkgs.callPackage ../lib/mkScript.nix { };
      in mkScript {
        name = "deploy-always-on-hc";
        script = ../packages/deploy-always-on/deploy-always-on-hc.sh;
        deps = with pkgs; [ bash coreutils git gnugrep jq nix ];
        description = "Launch the committed fleet deployment in a persistent hc terminal";
      };
    packages.x86_64-linux.deploy-opportunity =
      let
        pkgs = inputs.nixpkgs.legacyPackages.x86_64-linux;
        mkScript = pkgs.callPackage ../lib/mkScript.nix { };
      in mkScript {
        name = "deploy-opportunity";
        script = ../packages/deploy-opportunity/deploy-opportunity.sh;
        deps = [ self.packages.x86_64-linux.deploy-rs ]
          ++ (with pkgs; [ bash coreutils jq nix openssh util-linux ]);
        description = "Build, test, and confirm deployment of the opportunity laptop";
      };
    packages.x86_64-linux.flash-rpi =
      let
        pkgs = inputs.nixpkgs.legacyPackages.x86_64-linux;
        mkScript = pkgs.callPackage ../lib/mkScript.nix { };
      in mkScript {
        name = "flash-rpi";
        script = ../packages/flash-rpi/flash-rpi.sh;
        deps = with pkgs; [ bash coreutils findutils gawk gnugrep gnused nix parted python3 util-linux zstd ];
        description = "Build and flash a Raspberry Pi NixOS SD image with optional Wi-Fi setup";
      };

    packages.x86_64-linux.voyager-iso =
      self.nixosConfigurations.voyager-installer.config.system.build.isoImage;

    # Raspberry Pi SD card images (aarch64-linux, works on Pi 3 and Pi 4).
    # Built via: nix run .#flash-rpi -- <host>
    packages.aarch64-linux =
      let
        mkRpiSdImage = cfg:
          (cfg.extendModules {
            modules = [
              "${inputs.nixpkgs}/nixos/modules/installer/sd-card/sd-image-aarch64.nix"
              { sdImage.compressImage = false; }
            ];
          }).config.system.build.sdImage;
      in {
        rpi-base-sd-image = mkRpiSdImage self.nixosConfigurations.rpi-base;
        curiosity-sd-image = mkRpiSdImage self.nixosConfigurations.curiosity;
        perseverance-sd-image = mkRpiSdImage self.nixosConfigurations.perseverance;
        spirit-sd-image = mkRpiSdImage self.nixosConfigurations.spirit;
      };
  };
}
