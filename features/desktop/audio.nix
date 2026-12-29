{
  features.audio.nixos = { lib, pkgs, ... }: {
    # PipeWire replaces PulseAudio/JACK and provides compatibility layers
    services.pipewire = {
      enable = true;

      # Provide ALSA + PulseAudio compatibility
      alsa.enable = true;
      pulse.enable = true;
      jack.enable = false;

      # Use WirePlumber session manager (better policy handling)
      wireplumber.enable = true;
    };

    # Disable legacy PulseAudio service to avoid conflicts
    services.pulseaudio.enable = lib.mkForce false;

    # Helpful tools / profiles for troubleshooting
    environment.systemPackages = with pkgs; [
      pipewire
      wireplumber
      pavucontrol
      alsa-ucm-conf # extra UCM profiles (Apple laptops, etc.)
    ];

    # Provides the TTS backend Chromium/Brave/Firefox use for the Web Speech
    # API on Linux. Without it, speechSynthesis.getVoices() returns [] and
    # utterances fire synthesis-failed. espeak-ng is pulled in as the default
    # output module.
    #
    # On its own this just enables a per-user, local Unix-socket daemon — low
    # risk. The notable security implications come from how Brave is wired to
    # consume it; see features/desktop/brave/speech.nix for the full caveats.
    services.speechd.enable = true;
  };
}
