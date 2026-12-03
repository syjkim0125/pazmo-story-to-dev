#!/usr/bin/env bash
# Claude Code PreToolUse hook (Bash): before a `git commit`, check every final review file
# (docs/stories/*.review.md) that is new or changed in that repository with the story skill's
# check-review.sh. When one fails, exit 2 with the problems, so the commit does not run.
set -u
input=$(cat)
grep -Eq '(^|[;&|[:space:]("])git[[:space:]]([^;&|]*[[:space:]])?commit([[:space:]"]|$)' <<<"$input" || exit 0
cwd=$(sed -n 's/.*"cwd"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' <<<"$input" | head -1)
cddir=$(grep -Eo 'cd[[:space:]]+[^;&|"\\]+' <<<"$input" | head -1 | sed -E 's/^cd[[:space:]]+//; s/[[:space:]]+$//')
repo=""
for d in "$cddir" "$cwd"; do
  [ -n "$d" ] && [ -d "$d" ] && repo=$(git -C "$d" rev-parse --show-toplevel 2>/dev/null) && [ -n "$repo" ] && break
done
[ -z "$repo" ] && exit 0
files=$(git -C "$repo" status --porcelain -- 'docs/stories/*.review.md' 2>/dev/null | sed -E 's/^.. //')
[ -z "$files" ] && exit 0
here=$(cd "$(dirname "$0")" && pwd)
out=""
while IFS= read -r f; do
  r=$(bash "$here/../skills/story/scripts/check-review.sh" "$repo/$f") || out+="$r"$'\n'
done <<<"$files"
[ -z "$out" ] && exit 0
{
  echo "pazmo-story-to-dev: the final review file does not pass the kit's check, so this commit did not run. Fix these first:"
  printf '%s' "$out"
} >&2
exit 2
