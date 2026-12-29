# The Go binary behind the Linear mod (mods.nix copies the mod itself).
{ inputs, lib, ... }:
let
  # The mod pins this string and looks up ~/.local/share/herdr-linear/app/<it>/.
  linearVersion =
    let
      line = lib.findFirst (l: lib.hasPrefix "export const LINEAR_VERSION = " l) "" (
        lib.splitString "\n" (builtins.readFile "${inputs.herdr-linear}/app/mods/linear/main.js")
      );
      matched = builtins.match "export const LINEAR_VERSION = \"([^\"]+)\";" line;
    in
    if matched == null then
      throw "herdr-linear: LINEAR_VERSION not found in app/mods/linear/main.js"
    else
      builtins.head matched;
in
{
  features.herdr.home = { pkgs, ... }:
  let
    herdrLinear = pkgs.callPackage ../../../packages/herdr-linear {
      src = inputs.herdr-linear;
      version = linearVersion;
    };
  in
  {
    home.packages = [ herdrLinear ];

    # The mod never searches PATH. An executable at this exact path makes its
    # provision script print the path and exit, before curl. The script uses
    # $HOME/.local/share, not XDG_DATA_HOME.
    home.file.".local/share/herdr-linear/app/${linearVersion}/herdr-linear".source =
      lib.getExe herdrLinear;
  };
}
