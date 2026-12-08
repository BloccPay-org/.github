#!/usr/bin/env bash
# Runs check.py against pull request descriptions written here, one case per line, and prints PASS or FAIL for each.
set -u
here=$(cd "$(dirname "$0")" && pwd)
check="${CHECK:-$here/check.py}"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

failures=0
cases=0

# expect <name> <pass|fail> <text the output must contain> [head ref] [changed paths, one a line]: runs the check on
# the description in $body.
expect() {
  cases=$((cases + 1))
  files="$work/files"
  printf '%s' "${5:-}" > "$files"
  out=$(PR_BODY="$body" python3 "$check" --head-ref "${4:-feat/x}" --files-from "$files" 2>&1)
  rc=$?
  want_rc=0; [ "$2" = fail ] && want_rc=1
  if [ "$rc" = "$want_rc" ] && printf '%s' "$out" | grep -q -F -- "$3"; then
    echo "PASS $1"
  else
    echo "FAIL $1 (rc=$rc, wanted $want_rc and \"$3\")"; printf '%s\n' "$out" | sed 's/^/    /'
    failures=$((failures + 1))
  fi
}

header='| State or case | Entry point | Test or reason |
|---|---|---|'

body="Closes #1

## Variants checked

$header
| Quote shown | Crypto tab | \`switch.test.tsx\` case 3 |"
expect "one filled row passes" pass "lists 1 variant(s)"

body="Closes #1

## Variants checked

<!-- one row per state and entry point -->

$header
|  |  |  |"
expect "the template's empty row fails" fail "table has no filled row"

body="Closes #1

## Variants checked

$header
| <state> | <entry point> | <test or reason> |
| ... | TBD | n/a |
| - | — | … |"
expect "placeholder rows fail" fail "table has no filled row"

body="Closes #1

## Description

Fixes the switch."
expect "no section fails" fail "has no \"Variants checked\" section"

body=""
expect "an empty description fails" fail "has no \"Variants checked\" section"

body="Closes #1

<!--
## Variants checked

$header
| Quote shown | Crypto tab | case 3 |
-->"
expect "a table inside a comment does not count" fail "has no \"Variants checked\" section"

body="## Variants checked

$header

## Notes

$header
| Quote shown | Crypto tab | case 3 |"
expect "a table under a later heading does not count" fail "table has no filled row"

body="## Variants checked

$header

### Payout states

| Payment Held | admin retry route | \`retry.spec.ts\` held case |"
expect "a table under a subheading of the section counts" pass "lists 1 variant(s)"

body="### variants checked

| State or case | Entry point | Test or reason |
| :-- | :-: | --: |
| Expired quote | Back link | Not reachable: the link is hidden once the quote expires |"
expect "the heading at any level and in any case counts, with aligned separators" pass "lists 1 variant(s)"

body="## Variants checked
$header
| Quote shown | Crypto tab |  |"
expect "a row with an empty reason does not count" fail "table has no filled row"

body="## Variants checked
$header
| Live details | Resume after reload | covered by \`resume.test.tsx\` |
| Held | Bank tab | case 7 |"
expect "two filled rows are counted" pass "lists 2 variant(s)"

body="## Variants checked
$header
| \`a \\| b\` state | Crypto tab | case 2 |"
expect "an escaped pipe stays inside its cell" pass "lists 1 variant(s)"

body="## Variants checked"$'\r\n'"| State or case | Entry point | Test or reason |"$'\r\n'"|---|---|---|"$'\r\n'"| Held | Bank tab | case 7 |"
expect "a description with Windows line endings is read" pass "lists 1 variant(s)"

body=""
expect "a promotion from dev is skipped" pass "a promotion pull request" dev
expect "a promotion from staging is skipped" pass "a promotion pull request" staging
expect "a promotion from main is skipped" pass "a promotion pull request" main
expect "a release-please pull request is skipped" pass "a release-please pull request" "release-please--branches--main"
expect "a Dependabot pull request is skipped" pass "a Dependabot pull request" "dependabot/npm_and_yarn/axios-1.2.3"
expect "a docs-only pull request is skipped" pass "a docs-only pull request" feat/x $'docs/a.md\nCLAUDE.md\ndocs/img.png\n'
expect "a change with one code path is checked" fail "has no \"Variants checked\" section" feat/x $'docs/a.md\nsrc/a.ts\n'
expect "a branch merely named like a promotion is checked" fail "has no \"Variants checked\" section" dev-fix
expect "no list of changed paths runs the check" fail "has no \"Variants checked\" section" feat/x ""

echo "$((cases - failures)) of $cases cases passed"
[ "$failures" = 0 ]
