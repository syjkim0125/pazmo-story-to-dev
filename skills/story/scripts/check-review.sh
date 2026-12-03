#!/usr/bin/env bash
# Checks a final review file (docs/stories/<slug>.review.md) before the person sees it.
# Usage: bash check-review.sh <review file>
# Exits 0 when it passes; otherwise prints one line per problem and exits 1.
set -u
f="${1:?usage: check-review.sh <review file>}"
[ -f "$f" ] || { echo "check-review: no such file: $f"; exit 1; }

problems=0
say() { echo "check-review: $*"; problems=$((problems + 1)); }

section() { # print the body of section "## <n> ..." up to the next "## "
  awk -v n="$1" '
    /^## / { on = ($2 == n) ; next }
    on { print }
  ' "$f"
}

s4=$(section 4); s5=$(section 5); s6=$(section 6)

# Sections 5 and 6 are always present and never empty.
for n in 5 6; do
  grep -q "^## $n " "$f" || say "section $n is missing (write 없음 when it is empty)"
done
grep -q '^- ' <<<"$s5" || say "section 5 is empty: write '- 없음'"
grep -q '^- ' <<<"$s6" || say "section 6 is empty: write '- 없음'"

# The full test suite and the scanner left a result.
t=$(grep -m1 '^- 테스트:' <<<"$s4")
if [ -z "$t" ]; then say "section 4 has no '- 테스트:' line (the full test suite result, or 실행 안 함: reason)"
elif grep -q '<' <<<"$t"; then say "the '- 테스트:' line still has a placeholder: $t"; fi
sec=$(grep -m1 '^- 보안:' <<<"$s4")
if [ -z "$sec" ]; then say "section 4 has no '- 보안:' line"
elif ! grep -qE '스캐너 (ran|not run)' <<<"$sec"; then say "the '- 보안:' line does not say whether the scanner ran: $sec"; fi

# Every QA row: a FAIL example is fixed or has an allowed reason; a not-run example is in section 6.
allowed='\[(Unchanged와 충돌|결정과 충돌|예시가 틀린 듯|두 번 고쳐도 실패)\]'
while IFS='|' read -r _ id _ result _; do
  id=$(echo "$id" | tr -d ' '); result=$(echo "$result" | sed 's/^ *//; s/ *$//')
  [[ "$id" =~ ^E[0-9]+$ ]] || continue
  case "$result" in
    FAIL*)
      if ! grep -E "(^|[^0-9A-Za-z])$id([^0-9]|$)" <<<"$s5" | grep -qE "$allowed"; then
        say "$id failed and is not fixed: fix it in step 4, or list it in section 5 with one of [Unchanged와 충돌] [결정과 충돌] [예시가 틀린 듯] [두 번 고쳐도 실패] ('already so before this branch' is not a reason for an example)"
      fi ;;
    "not run"*|"실행 안 함"*)
      grep -qE "(^|[^0-9A-Za-z])$id([^0-9]|$)" <<<"$s6" || say "$id did not run: name it in section 6 with the reason" ;;
  esac
done < <(grep -E '^\| *E[0-9]+ *\|' "$f")

if [ "$problems" -gt 0 ]; then exit 1; fi
echo "check-review: ok"
