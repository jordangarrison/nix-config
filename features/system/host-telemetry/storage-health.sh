# Run independently of the collector: failed exports must not hide a full disk.
set -euo pipefail
export LC_ALL=C

df --local --output=source,pcent,target | while read -r device used mount; do
  [[ $device == /dev/* && $used == *% ]] || continue
  if (( ${used%\%} >= 90 )); then
    echo "<2>Critical: $mount is $used full"
  elif (( ${used%\%} >= 80 )); then
    echo "<4>Warning: $mount is $used full"
  fi
done

[[ -n ${MAPLE_STATE:-} ]] || exit 0
if ! committed=$(jq -er '.committedAt | strings | select(length > 0)' "$MAPLE_STATE") ||
   ! last=$(date -d "$committed" +%s); then
  echo '<3>Maple: missing or invalid checkpoint registry'
  exit 0
fi
age=$(( $(date +%s) - last ))
if (( age >= 7200 )); then
  echo "<3>Maple: last promoted checkpoint is $((age / 60)) minutes old"
fi
# Read only Maple's own retry count since the last promotion. Never forward
# the underlying database error or count duplicate journal entries as retries.
message=$(journalctl -q -u maple.service --since "@$last" -o cat -n 1 \
  --grep 'checkpoint refresh failed [0-9]+ time' || { rc=$?; [[ $rc == 1 ]] || exit "$rc"; })
if [[ $message =~ checkpoint\ refresh\ failed\ ([0-9]+)\ time ]]; then
  failures=${BASH_REMATCH[1]}
  if (( failures >= 2 )); then
    echo "<3>Maple: $failures consecutive checkpoint failures"
  fi
fi
