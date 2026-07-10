#!/bin/bash
# QueuePulse — launch finalizer. Fills in the real launch values in one shot.
#
# Usage:
#   bash tools/finalize.sh <FORM_URL> <LP_URL>
#
#   FORM_URL  Formspree endpoint, e.g. https://formspree.io/f/XXXXXXXX
#   LP_URL    deployed landing page URL, e.g. https://queue-pulse.vercel.app
#
# What it does:
#   1. landing/index.html : waitlist form action  → FORM_URL
#   2. README.md          : waitlist link         → LP_URL
#   3. rebuilds the gem (queue_pulse-<version>.gem)
set -euo pipefail
cd "$(dirname "$0")/.."

FORM_URL="${1:?usage: bash tools/finalize.sh <FORM_URL> <LP_URL>}"
LP_URL="${2:?usage: bash tools/finalize.sh <FORM_URL> <LP_URL>}"

sed -i '' "s|https://formspree.io/f/your-id|${FORM_URL}|" landing/index.html
sed -i '' "s|https://queuepulse.dev|${LP_URL}|g" README.md

echo "updated: landing/index.html (form action)"
echo "updated: README.md (waitlist link)"

gem build queue_pulse.gemspec
echo
echo "Done. Next:"
echo "  git add -A && git commit -m 'Finalize launch URLs'"
echo "  # create empty public repo michiya-59/queue_pulse on github.com, then:"
echo "  git remote add origin git@github.com:michiya-59/queue_pulse.git"
echo "  git push -u origin main"
echo "  gem push queue_pulse-*.gem"
