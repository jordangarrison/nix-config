{ pkgs, hub }:
pkgs.writeShellScriptBin "start" ''
  set -eu
  umask 077
  test -s /var/lib/garage-hub/hub.sqlite
  test -n "$ENCRYPTION_KEY"
  export HOST=127.0.0.1 HUB_DEMO_MODE=false
  export DATABASE_PATH=/var/lib/garage-hub/hub.sqlite
  export HUB_WEB_DIST=${hub}/web/dist
  cd ${hub}
  exec ${pkgs.bun}/bin/bun server/main.js
''
