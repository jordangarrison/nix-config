let
  matches = ../../users/jordangarrison/tools/espanso/match/base.yml;
in
{
  # Text expander matches. Espanso itself is not installed here.
  features.shell.homeLinux.home.file.".config/espanso/match/base.yml".source = matches;
  features.shell.homeDarwin.home.file."Library/Application Support/espanso/match/base.yml".source = matches;
}
