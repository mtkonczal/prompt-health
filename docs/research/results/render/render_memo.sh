#!/usr/bin/env bash
# Renders the CBO-style memo (markdown source of truth) to a standalone HTML page. Run from the repository root:
#   bash docs/research/results/render/render_memo.sh
set -euo pipefail
here="docs/research/results"
pandoc "$here/cbo_style_memo_permanent_eptc.md" \
  --from markdown+hard_line_breaks --to html5 --standalone \
  --template "$here/render/memo.html5" --lua-filter "$here/render/memo.lua" \
  --section-divs --reference-location=section \
  --metadata pagetitle="PROMPT estimate: permanently extending the expanded premium tax credit" \
  --output "$here/cbo_style_memo_permanent_eptc.html"
echo "wrote $here/cbo_style_memo_permanent_eptc.html"
