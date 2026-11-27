#!/usr/bin/env bash
# Checks the performance goals (SLAs) against the dashboard statistics of a run.
#
#   ./scripts/check-slas.sh smoke
#
# smoke, load and soak: the run fails when a goal is missed.
# stress and spike: they are meant to push the server past its limits, so the
# results are reported but never fail the run.
# Goals can be changed with environment variables (see the defaults below).
set -euo pipefail

profile="${1:-smoke}"
root="$(cd "$(dirname "$0")/.." && pwd)"
stats="$root/results/$profile/report/statistics.json"

if [[ ! -f "$stats" ]]; then
  echo "No statistics found at $stats. Run ./scripts/run.sh $profile first." >&2
  exit 1
fi

login_p95_ms="${SLA_LOGIN_P95_MS:-500}"
userinfo_p95_ms="${SLA_USERINFO_P95_MS:-200}"
max_error_pct="${SLA_ERROR_PCT:-1}"
# 50 users repeat a journey of about 4 steps with 1 s of think time each (~4 s per journey),
# so the load profile can produce about 12 logins per second at most.
min_login_throughput="${SLA_LOGIN_THROUGHPUT:-7}"

# Numbers are rounded to one decimal so the summary table stays readable
value() {
  jq -r --arg label "$1" --arg field "$2" \
    '.[$label][$field] | if type == "number" then (. * 10 | round / 10 | tostring) else "n/a" end' "$stats"
}
less_than() { awk -v a="$1" -v b="$2" 'BEGIN { exit !(a + 0 < b + 0) }'; }
at_least() { awk -v a="$1" -v b="$2" 'BEGIN { exit !(a + 0 >= b + 0) }'; }

failures=0
rows=""
check() {
  local name="$1" actual="$2" goal="$3" ok="$4"
  local result="✅ met"
  if [[ "$actual" == "n/a" ]]; then
    result="⚠️ no data"
    failures=$((failures + 1))
  elif [[ "$ok" != "yes" ]]; then
    result="❌ missed"
    failures=$((failures + 1))
  fi
  rows+="| $name | $actual | $goal | $result |"$'\n'
}

login_p95="$(value "Log in" pct2ResTime)"
userinfo_p95="$(value "Get user info" pct2ResTime)"
error_pct="$(value "Total" errorPct)"
login_throughput="$(value "Log in" throughput)"

check "Log in, 95th percentile (ms)" "$login_p95" "< $login_p95_ms" "$(less_than "$login_p95" "$login_p95_ms" && echo yes || echo no)"
check "Get user info, 95th percentile (ms)" "$userinfo_p95" "< $userinfo_p95_ms" "$(less_than "$userinfo_p95" "$userinfo_p95_ms" && echo yes || echo no)"
check "Error rate (%)" "$error_pct" "< $max_error_pct" "$(less_than "$error_pct" "$max_error_pct" && echo yes || echo no)"
if [[ "$profile" == "load" ]]; then
  check "Logins per second" "$login_throughput" ">= $min_login_throughput" "$(at_least "$login_throughput" "$min_login_throughput" && echo yes || echo no)"
fi

summary="### Performance goals · $profile profile"$'\n\n'"| Metric | Result | Goal | Status |"$'\n'"|---|---|---|---|"$'\n'"$rows"
echo "$summary"
if [[ -n "${GITHUB_STEP_SUMMARY:-}" ]]; then
  echo "$summary" >> "$GITHUB_STEP_SUMMARY"
fi

case "$profile" in
  stress|spike)
    echo "The $profile profile reports its results but does not fail the run."
    exit 0
    ;;
esac

if (( failures > 0 )); then
  echo "$failures goal(s) missed." >&2
  exit 1
fi
echo "Every goal was met."
