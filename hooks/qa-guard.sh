#!/usr/bin/env bash
# Refuses to run a QA script (qa/<name>.sh) that could delete more than its own temp folder.
#
# As a Claude Code PreToolUse hook (Bash): reads the hook JSON on stdin. When the command runs a
# script under a qa/ folder, it checks that script and its siblings for the same story, and exits 2
# with the reasons when one breaks a rule, so the command does not run.
# As a command: qa-guard.sh --lint <file>...  prints the problems and exits 1 when there are any.
#
# Rules: `set -u` near the top; every `rm -r` target that holds a variable uses ${VAR:?};
# no `rm -r` of /, ~, ., .. or *; every `X=$(mktemp ...)` is followed by `||` (stop when it fails).
set -u

lint() { # lint <file>: prints one line per problem
  local f="$1" n line rest
  head -n 15 "$f" | grep -Eq '^[[:space:]]*set[[:space:]]+(-[a-zA-Z]*u|-o[[:space:]]+nounset)' \
    || echo "$f: no 'set -u' in the first 15 lines"
  while IFS= read -r line; do
    n=${line%%:*}; rest=${line#*:}
    case "$rest" in \#*) continue ;; esac
    while IFS= read -r seg; do
      [ -z "$seg" ] && continue
      if grep -Eq '[[:space:]]"?(/|~|\.|\.\.|\*)"?([[:space:]]|$)' <<<"$seg "; then
        echo "$f:$n: rm -r of /, ~, ., .. or *: $rest"
      fi
      if sed -E 's/\$\{[A-Za-z_][A-Za-z0-9_]*:\?[^}]*\}//g' <<<"$seg" | grep -q '\$'; then
        echo "$f:$n: rm -r on a variable that could be empty; write \"\${VAR:?}\": $rest"
      fi
    done < <(grep -Eo "(^|[;&|[:space:]'\"(])rm[[:space:]]+(-[a-zA-Z]*[rR][a-zA-Z]*|--recursive)[^;&|')]*" <<<"$rest")
    if grep -Eq '=[[:space:]]*"?\$\([[:space:]]*mktemp' <<<"$rest" && ! grep -q '||' <<<"$rest"; then
      echo "$f:$n: mktemp without '|| exit 1': a failed mktemp leaves the variable empty: $rest"
    fi
  done < <(grep -n '' "$f")
}

if [ "${1:-}" = "--lint" ]; then
  shift; out=""
  for f in "$@"; do out+=$(lint "$f"); [ -n "$out" ] && out+=$'\n'; done
  out=$(sed '/^$/d' <<<"$out")
  [ -z "$out" ] && exit 0
  echo "$out"; exit 1
fi

# Hook mode.
input=$(cat)
cmd_has_qa=$(grep -Eo '(bash|sh|\./)[[:space:]]*[^[:space:]"'"'"';|&]*qa/[A-Za-z0-9._-]+\.sh' <<<"$input" | head -5)
[ -z "$cmd_has_qa" ] && exit 0
cwd=$(sed -n 's/.*"cwd"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' <<<"$input" | head -1)
cddir=$(grep -Eo 'cd[[:space:]]+[^;&|"\\]+' <<<"$input" | head -1 | sed -E 's/^cd[[:space:]]+//; s/[[:space:]]+$//')
problems=""
while IFS= read -r hit; do
  path=$(grep -Eo '[^[:space:]]*qa/[A-Za-z0-9._-]+\.sh' <<<"$hit" | sed -E 's#^(bash|sh)##; s#^\./##')
  for base in "" "$cddir" "$cwd"; do
    case "$path" in /*) cand="$path" ;; *) [ -n "$base" ] || continue; cand="$base/$path" ;; esac
    if [ -f "$cand" ]; then
      dir=$(dirname "$cand"); name=$(basename "$cand" .sh); slug=${name%.run}
      files="$cand"
      for sib in "$dir/$slug.sh" "$dir/$slug.run.sh"; do [ -f "$sib" ] && [ "$sib" != "$cand" ] && files="$files"$'\n'"$sib"; done
      while IFS= read -r g; do problems+=$(lint "$g"); [ -n "$problems" ] && problems+=$'\n'; done <<<"$files"
      break
    fi
  done
done <<<"$cmd_has_qa"
problems=$(sed '/^$/d' <<<"$problems")
[ -z "$problems" ] && exit 0
{
  echo "pazmo-story-to-dev qa-guard refused to run this QA script. Fix these lines first:"
  echo "$problems"
  echo "Make temp folders with T=\$(mktemp -d) || exit 1, delete them with rm -rf \"\${T:?}\", and start the script with set -u."
} >&2
exit 2
