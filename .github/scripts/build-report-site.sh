#!/usr/bin/env bash
# Builds the GitHub Pages site: the JMeter dashboard of the run and a landing page.
# Expects the results artifact in downloads/<profile>/report.
set -euo pipefail

profile="${PROFILE:-smoke}"
source_dir="downloads/$profile/report"
site="site"
mkdir -p "$site"

summary="No dashboard for this run."
if [[ -f "$source_dir/index.html" ]]; then
  cp -r "$source_dir" "$site/dashboard"
  if [[ -f "$source_dir/statistics.json" ]]; then
    summary="$(jq -r '
      "\(.Total.sampleCount) requests · \(.Total.errorPct | . * 100 | round / 100)% errors · log in p95 \(."Log in".pct2ResTime | round) ms · \(."Log in".throughput | . * 10 | round / 10) logins/s"
    ' "$source_dir/statistics.json")"
  fi
fi

run_info="#${GITHUB_RUN_NUMBER:-local} · $(date -u '+%Y-%m-%d %H:%M UTC') · $(echo "${GITHUB_SHA:-local}" | cut -c1-7)"
sed -e "s|RUN_INFO|$run_info|" -e "s|PROFILE|$profile|" -e "s|SUMMARY|$summary|" report/index.html > "$site/index.html"
touch "$site/.nojekyll"
echo "Site built:" && ls -la "$site"
