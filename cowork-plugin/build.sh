#!/usr/bin/env bash
# Rebuild the installable Cowork plugin from the project's own files.
#
# 1. Sync the plugin's shared copies from their sources in this repo (stale files removed):
#      .claude/agents/*.md        -> shared/agents/     (Claude Code frontmatter stripped)
#      docs/stacks/*.md           -> shared/stacks/
#      docs/projects/*.md         -> shared/projects/
#      docs/playbooks/*.md        -> shared/playbooks/
#      config/sources.json, config/targets.example.json -> shared/config/
#      "## Report format" section of .claude/commands/prep-testing.md -> shared/report-format.md
#    Hand-maintained (not synced): skills/*/SKILL.md, shared/cowork-environment.md,
#    shared/ARCHITECTURE.md, shared/demo/.
# 2. Write the plugin.json version into both READMEs (fails if a marker is missing).
# 3. Zip the plugin into cowork-plugin/ai-qa-agents.plugin
#
# Usage: ./cowork-plugin/build.sh   (then install the .plugin file in Cowork)
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
PLUGIN="$ROOT/cowork-plugin/ai-qa-agents"

python3 - "$ROOT" "$PLUGIN" <<'PY'
import glob, os, re, shutil, sys, zipfile

root, plugin = sys.argv[1], sys.argv[2]
shared = os.path.join(plugin, "shared")

def fail(msg):
    sys.exit(f"build.sh: {msg}")

def strip_frontmatter(text, path):
    # Remove only a leading YAML block: '---' on line 1 up to the next '---' line.
    # Files without frontmatter are copied whole; later '---' rules in the body are kept.
    if text.startswith("---\n"):
        m = re.match(r"---\n.*?\n---\n", text, flags=re.S)
        if not m:
            fail(f"{path}: frontmatter opened but never closed")
        text = text[m.end():].lstrip("\n")
    if not text.strip():
        fail(f"{path}: nothing left after stripping frontmatter")
    return text

def sync_dir(pattern, dest, transform=None):
    sources = sorted(glob.glob(os.path.join(root, pattern)))
    if not sources:
        fail(f"no files match {pattern}")
    os.makedirs(dest, exist_ok=True)
    wanted = {os.path.basename(s) for s in sources}
    for src in sources:
        text = open(src, encoding="utf-8").read()
        if transform:
            text = transform(text, src)
        path = os.path.join(dest, os.path.basename(src))
        if not os.path.exists(path) or open(path, encoding="utf-8").read() != text:
            open(path, "w", encoding="utf-8").write(text)   # overwrite in place
    stale = sorted(set(os.listdir(dest)) - wanted)
    for name in stale:                                       # copies of renamed/deleted sources
        os.remove(os.path.join(dest, name))
    note = f", removed {', '.join(stale)}" if stale else ""
    print(f"  {pattern:24} -> shared/{os.path.basename(dest)}/ ({len(sources)}{note})")

print("Syncing shared copies:")
sync_dir(".claude/agents/*.md", os.path.join(shared, "agents"), strip_frontmatter)
sync_dir("docs/stacks/*.md", os.path.join(shared, "stacks"))
sync_dir("docs/projects/*.md", os.path.join(shared, "projects"))
sync_dir("docs/playbooks/*.md", os.path.join(shared, "playbooks"))

cfg = os.path.join(shared, "config")
os.makedirs(cfg, exist_ok=True)
for name in ("sources.json", "targets.example.json"):
    shutil.copyfile(os.path.join(root, "config", name), os.path.join(cfg, name))
print("  config/*.json            -> shared/config/")

prep = open(os.path.join(root, ".claude/commands/prep-testing.md"), encoding="utf-8").read()
# Take "## Report format" up to the next level-2 heading that is outside a code fence
# (the template itself contains "## …" lines inside its fenced block).
section, inside, fenced = [], False, False
for line in prep.splitlines(keepends=True):
    if line.startswith("```"):
        fenced = not fenced
    if not fenced and line.startswith("## "):
        if inside:
            break
        inside = line.strip() == "## Report format"
    if inside:
        section.append(line)
if not section:
    fail("could not find '## Report format' in prep-testing.md")
if fenced:
    fail("unbalanced code fence in prep-testing.md")
open(os.path.join(shared, "report-format.md"), "w", encoding="utf-8").write("".join(section))
print("  prep-testing.md report   -> shared/report-format.md")

import json
version = json.load(open(os.path.join(plugin, ".claude-plugin", "plugin.json")))["version"]
stamps = [
    (os.path.join(plugin, "README.md"), r"(\*\*Version:\*\* )\d+\.\d+\.\d+"),
    (os.path.join(root, "README.md"), r"(\*\*Plugin version:\*\* )\d+\.\d+\.\d+"),
    (os.path.join(root, "README.md"), r"(Cowork plugin \*\*)\d+\.\d+\.\d+(?=\*\*)"),
]
for path, pattern in stamps:
    text = open(path, encoding="utf-8").read()
    new_text, n = re.subn(pattern, lambda m: m.group(1) + version, text)
    if n == 0:
        fail(f"version marker {pattern!r} not found in {os.path.relpath(path, root)}")
    if new_text != text:
        open(path, "w", encoding="utf-8").write(new_text)
plugin_readme = open(os.path.join(plugin, "README.md"), encoding="utf-8").read()
if f"| {version} |" not in plugin_readme:
    print(f"  warning: no changelog row for {version} in the plugin README")
print(f"  README versions         -> {version}")

out = os.path.join(root, "cowork-plugin", "ai-qa-agents.plugin")
with zipfile.ZipFile(out, "w", zipfile.ZIP_DEFLATED) as z:
    for base, dirs, files in os.walk(plugin):
        dirs.sort()
        for name in sorted(files):
            if name == ".DS_Store":
                continue
            path = os.path.join(base, name)
            z.write(path, os.path.relpath(path, plugin))
print(f"Built cowork-plugin/ai-qa-agents.plugin (version {version})")
PY
