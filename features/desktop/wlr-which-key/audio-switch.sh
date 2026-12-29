profile="${1:-toggle}"

notify() {
  local level="$1"
  local title="$2"
  local body="$3"
  local icon="${4:-}"

  if command -v noctalia-shell >/dev/null 2>&1; then
    local toast_type="notice"
    local duration=2500
    if [[ "$level" == "critical" ]]; then
      toast_type="error"
      duration=5000
    fi
    local payload
    payload=$(jq -cn       --arg title "$title"       --arg body "$body"       --arg icon "$icon"       --arg type "$toast_type"       --argjson duration "$duration"       '{title: $title, body: $body, icon: $icon, type: $type, duration: $duration}')
    if noctalia-shell ipc --any-display call toast send "$payload" >/dev/null 2>&1; then
      return 0
    fi
  fi

  notify-send -u "$level" -a "Audio Switch"     -h string:x-canonical-private-synchronous:audio-switch     "$title" "$body" 2>/dev/null || true
}

dump=$(pw-dump)

find_node() {
  local media_class="$1"
  local match="$2"
  jq -r --arg cls "$media_class" --arg m "$match" '
    [ .[]
      | select(.type == "PipeWire:Interface:Node")
      | select(.info.props."media.class" == $cls)
      | select((.info.props."node.description" // "") | contains($m))
      | .id
    ] | first // empty
  ' <<<"$dump"
}

if [[ "$profile" == "toggle" ]]; then
  current_sink=$(wpctl inspect @DEFAULT_AUDIO_SINK@ | sed -n 's/^id \([0-9][0-9]*\),.*/\1/p')
  dell_sink=$(find_node "Audio/Sink" "Dell HR024")
  if [[ -n "$dell_sink" && "$current_sink" == "$dell_sink" ]]; then
    profile="earphones"
  else
    profile="headphones"
  fi
fi

case "$profile" in
  headphones)
    label="Headphones (Dell HR024)"
    icon="headset"
    sink_match="Dell HR024"
    source_match="Dell HR024"
    ;;
  earphones)
    label="Earphones (Starship + C920)"
    icon="ear"
    sink_match="Starship/Matisse"
    source_match="HD Pro Webcam C920"
    ;;
  *)
    echo "Usage: audio-switch [toggle|headphones|earphones]" >&2
    exit 2
    ;;
esac

sink_id=$(find_node "Audio/Sink" "$sink_match")
source_id=$(find_node "Audio/Source" "$source_match")

if [[ -z "$sink_id" || -z "$source_id" ]]; then
  missing=""
  [[ -z "$sink_id" ]] && missing="output ($sink_match)"
  if [[ -z "$source_id" ]]; then
    [[ -n "$missing" ]] && missing="$missing and "
    missing="${missing}input ($source_match)"
  fi
  echo "audio-switch: missing $missing" >&2
  notify critical "Audio Switch Failed" "Missing $missing"
  exit 1
fi

wpctl set-default "$sink_id"
wpctl set-default "$source_id"
notify normal "Audio Switched" "$label" "$icon"
