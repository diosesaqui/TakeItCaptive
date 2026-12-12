#!/bin/sh
# Xcode Cloud runs this right after cloning the repo.
#
# Config/Secrets.xcconfig is gitignored, so a cloud build never has it. This
# writes it from the workflow's secret environment variables:
#   POSTHOG_API_KEY   PostHog project key (phc_...)
#   CLAUDE_PROXY_URL  the answer proxy, e.g. https://takeitcaptive-proxy.<you>.workers.dev
#   POSTHOG_HOST      optional, defaults to https://us.i.posthog.com
#
# Values are never printed. The build stops if a required one is missing.
set -eu

missing=""
[ -n "${POSTHOG_API_KEY:-}" ] || missing="$missing POSTHOG_API_KEY"
[ -n "${CLAUDE_PROXY_URL:-}" ] || missing="$missing CLAUDE_PROXY_URL"
if [ -n "$missing" ]; then
  echo "error: missing Xcode Cloud environment variable(s):$missing" >&2
  echo "error: add them as secrets in the workflow's Environment settings." >&2
  exit 1
fi

posthog_host="${POSTHOG_HOST:-https://us.i.posthog.com}"

# .xcconfig treats // as the start of a comment, so URLs are written with
# /$()/ in place of //, which Xcode expands back to //.
escape_url() {
  printf '%s' "$1" | sed 's#//#/$()/#g'
}

# ci_scripts sits next to the Xcode project, at the repo root.
config_dir="$(cd "$(dirname "$0")/.." && pwd)/Config"
mkdir -p "$config_dir"
umask 077
{
  echo "// Written by ci_scripts/ci_post_clone.sh for Xcode Cloud. Do not commit."
  echo "POSTHOG_API_KEY = ${POSTHOG_API_KEY}"
  echo "POSTHOG_HOST = $(escape_url "$posthog_host")"
  echo "CLAUDE_PROXY_URL = $(escape_url "$CLAUDE_PROXY_URL")"
} > "$config_dir/Secrets.xcconfig"

echo "Wrote Config/Secrets.xcconfig (values hidden)."
