# WSL/Ubuntu box: terminal environment only.
{ config, ... }: {
  hosts.home."jordangarrison@normandy" = {
    owner = "jordangarrison";
    features = [ config.features.terminal ];
  };
}
