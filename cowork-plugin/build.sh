#!/usr/bin/env bash
# Rebuild the installable Cowork plugin from the project's own files.
# 1. Sync the shared copies from their sources in this repo:
#      .claude/agents/*.md   -> shared/agents/   (frontmatter stripped)
#      docs/stacks/*.md      -> shared/stacks/
#      docs/projects/*.md    -> shared/projects/
#      config/sources.json, config/targets.example.json -> shared/config/
# 2. Zip the plugin into cowork-plugin/ai-qa-agents.plugin
# Usage: ./cowork-plugin/build.sh   (then install the .plugin file in Cowork)
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
PLUGIN="$ROOT/cowork-plugin/ai-qa-agents"
SHARED="$PLUGIN/shared"
mkdir -p "$SHARED/agents" "$SHARED/stacks" "$SHARED/projects" "$SHARED/config"
for f in "$ROOT"/.claude/agents/*.md; do
  awk 'BEGIN{n=0} /^---$/ && n<2 {n++; next} n>=2' "$f" > "$SHARED/agents/$(basename "$f")"
done
cp "$ROOT"/docs/stacks/*.md "$SHARED/stacks/"
cp "$ROOT"/docs/projects/*.md "$SHARED/projects/"
cp "$ROOT/config/sources.json" "$ROOT/config/targets.example.json" "$SHARED/config/"
cd "$PLUGIN"
python3 - "$ROOT/cowork-plugin/ai-qa-agents.plugin" <<'PY'
import os, sys, zipfile
out = sys.argv[1]
with zipfile.ZipFile(out, "w", zipfile.ZIP_DEFLATED) as z:
    for base, dirs, files in os.walk("."):
        dirs.sort()
        for name in sorted(files):
            if name == ".DS_Store":
                continue
            path = os.path.join(base, name)
            z.write(path, os.path.relpath(path, "."))
PY
echo "Built cowork-plugin/ai-qa-agents.plugin (version $(python3 -c "import json;print(json.load(open('.claude-plugin/plugin.json'))['version'])"))"
