{
  features.session.nixos = { pkgs, ... }: {
    users.users.jordangarrison.packages = [
      # Clear the executable-stack flag on better-sqlite3. glibc 2.41+ rejects
      # dlopen of shared libraries with RWE GNU_STACK.
      # https://github.com/NixOS/nixpkgs/issues/487524
      (pkgs.session-desktop.overrideAttrs (old: {
        postFixup = (old.postFixup or "") + ''
          for f in $(find $out -name "*.node" -type f); do
            if ${pkgs.prelink}/bin/execstack -q "$f" 2>/dev/null | grep -q '^X'; then
              ${pkgs.prelink}/bin/execstack -c "$f"
            fi
          done
        '';
      }))
    ];
  };
}
