{
  hosts.nixos.perseverance.module = { pkgs, ... }: {
    systemd.timers.network-monitor = {
      wantedBy = [ "timers.target" ];
      timerConfig = {
        OnBootSec = "30s";
        OnUnitActiveSec = "1min";
        AccuracySec = "1s";
      };
    };

    systemd.services.network-monitor = {
      description = "Check Wi-Fi gateway, internet, and Endeavour's Maple endpoint";
      path = with pkgs; [ curl iproute2 iputils ];
      serviceConfig = {
        Type = "oneshot";
        DynamicUser = true;
        TimeoutStartSec = "20s";
      };

      # Run even when the network is down. Each sample goes to the local journal,
      # which the host's existing collector forwards to Maple when reachable.
      script = ''
        probe_http() {
          local interface="$1" url="$2" expected="$3"
          local result status seconds exit_code=0 outcome=failed
          result=$(curl --ipv4 --interface "$interface" --noproxy '*' \
            --silent --output /dev/null --connect-timeout 3 --max-time 5 \
            --write-out '%{http_code} %{time_total}' "$url") || exit_code=$?
          read -r status seconds <<< "$result"
          if (( exit_code == 0 )) && [[ $status == $expected ]]; then
            outcome=ok
          fi
          printf '{"outcome":"%s","http_status":"%s","curl_exit":%s,"duration_seconds":%s}' \
            "$outcome" "''${status:-000}" "$exit_code" "''${seconds:-0}"
        }

        wifi=wlan0
        routes=$(ip -4 -o route show default dev "$wifi")
        read -r _ next_hop gateway _ <<< "$routes"
        gateway_status=no_route
        if [[ $next_hop == via && -n $gateway ]]; then
          gateway_status=failed
          if ping -n -I "$wifi" -c 1 -W 2 "$gateway" >/dev/null 2>&1; then
            gateway_status=ok
          fi
        fi

        internet=$(probe_http "$wifi" 'https://www.gstatic.com/generate_204' 204)
        # A successful page or sign-in redirect proves the HTTPS frontend is up.
        maple=$(probe_http tailscale0 'https://maple.jordangarrison.dev/' '[23][0-9][0-9]')
        printf '{"event":"network_probe","gateway":"%s","internet":%s,"endeavour_maple":%s}\n' \
          "$gateway_status" "$internet" "$maple"
      '';
    };
  };
}
