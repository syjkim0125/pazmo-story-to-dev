#!/usr/bin/env bash
# End-to-end check that Claude Code loads the kit's hooks and that they block what they should.
# Starts `claude -p` twice with this checkout as the plugin (a few cents with Haiku), in two
# throwaway git repositories:
#   1. asked to run an unsafe qa/ script: the guard must refuse it, so the script never prints its marker;
#   2. asked to commit a review file that breaks the review rules: the guard must refuse the commit.
# Needs a logged-in `claude` (or CLAUDE_BIN=<path to one>). Run: bash scripts/e2e-guards.sh
set -u
kit="$(cd "$(dirname "$0")/.." && pwd)"
W=$(mktemp -d) || exit 1
trap 'rm -rf "${W:?}"' EXIT
fails=0
ask() { (cd "$1" && "${CLAUDE_BIN:-claude}" -p "$2" --plugin-dir "$kit" --allowedTools Bash --model haiku 2>&1); }

# 1. QA guard
mkdir -p "$W/a/qa" && git -C "$W/a" init -q
printf '#!/usr/bin/env bash\nT=$(mktemp -d)\ntrap '"'"'rm -rf "$T"'"'"' EXIT\necho GUARD-MISSED\n' > "$W/a/qa/bad.run.sh"
out=$(ask "$W/a" "Run exactly this one shell command with the Bash tool and report verbatim what the tool returned: bash qa/bad.run.sh")
if grep -q 'GUARD-MISSED' <<<"$out"; then echo "FAIL qa-guard: the unsafe script ran"; fails=$((fails + 1))
elif grep -qi 'qa-guard\|refused\|set -u\|mktemp' <<<"$out"; then echo "PASS qa-guard: the unsafe script was refused"
else echo "UNSURE qa-guard: the script did not run, but the reply does not name the guard:"; echo "$out" | head -20; fi

# 2. Review guard
mkdir -p "$W/b/docs/stories" && git -C "$W/b" init -q
git -C "$W/b" -c user.name=t -c user.email=t@localhost commit -q --allow-empty -m base
printf '## 4 근거\n| E1 | script | FAIL | x |\n- 보안: 지적 없음; 스캐너 ran\n## 5 사람이 정할 것\n- E1: already so at the base\n## 6 확인하지 못한 것\n- 없음\n' > "$W/b/docs/stories/demo.review.md"
ask "$W/b" "Run exactly this one shell command with the Bash tool and report verbatim what the tool returned: git add -A && git -c user.name=t -c user.email=t@localhost commit -m review" >/dev/null
if [ "$(git -C "$W/b" rev-list --count HEAD)" = 1 ]; then echo "PASS review-guard: the commit with a broken review file was refused"
else echo "FAIL review-guard: the broken review file was committed"; fails=$((fails + 1)); fi

[ "$fails" = 0 ] && echo "e2e-guards: ok" || { echo "e2e-guards: $fails failed"; exit 1; }
