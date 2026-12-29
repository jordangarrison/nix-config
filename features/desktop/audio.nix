{
  features.audio = {
    nixos.imports = [ ../../modules/nixos/audio/pipewire.nix ../../modules/nixos/audio/speech-dispatcher.nix ];
  };
}
