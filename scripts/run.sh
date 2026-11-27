#!/usr/bin/env bash
# Runs one load profile in non-GUI mode and builds the HTML dashboard.
#
#   ./scripts/run.sh smoke            # or load, stress, spike, soak
#   ./scripts/run.sh load -Jhost=...  # extra JMeter options go after the profile
#
# Results go to results/<profile>/: results.jtl, jmeter.log and report/index.html
set -euo pipefail

profile="${1:-smoke}"
shift || true

root="$(cd "$(dirname "$0")/.." && pwd)"
props="$root/profiles/$profile.properties"
if [[ ! -f "$props" ]]; then
  echo "Unknown profile '$profile'. Use one of: smoke, load, stress, spike, soak" >&2
  exit 1
fi

jmeter_bin="${JMETER:-jmeter}"
out="$root/results/$profile"
rm -rf "$out"
mkdir -p "$out"

# The dashboard only shows the user journeys, not the setup and teardown of test users
journeys='^(Log in|Get user info|Refresh the token|Validate the token|Log out|Wrong password)$'

echo "Running the '$profile' profile ($(grep -E '^(users|duration|extra.users)=' "$props" | tr '\n' ' '))"
"$jmeter_bin" -n \
  -t "$root/test-plans/identity-load-test.jmx" \
  -q "$props" \
  -Jusers.file="$root/data/users.csv" \
  -Jjmeter.reportgenerator.sample_filter="$journeys" \
  -l "$out/results.jtl" \
  -j "$out/jmeter.log" \
  -e -o "$out/report" \
  "$@"

echo "Dashboard: $out/report/index.html"
