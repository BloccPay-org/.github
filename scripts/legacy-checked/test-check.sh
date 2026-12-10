#!/usr/bin/env bash
# Runs check.py against pull request descriptions written here, one case per line, and prints PASS or FAIL for each.
set -u
here=$(cd "$(dirname "$0")" && pwd)
check="${CHECK:-$here/check.py}"

failures=0
cases=0

# expect <name> <pass|fail|warn> <text the output must contain> [head ref]: runs the check on the description in $body.
# pass and fail run with --mode fail; warn runs with --mode warn and wants exit 0 with a warning.
expect() {
  cases=$((cases + 1))
  mode=fail; want_rc=0
  [ "$2" = fail ] && want_rc=1
  [ "$2" = warn ] && mode=warn
  out=$(PR_BODY="$body" python3 "$check" --head-ref "${4:-feat/x}" --mode "$mode" 2>&1)
  rc=$?
  if [ "$rc" = "$want_rc" ] && printf '%s' "$out" | grep -q -F -- "$3"; then
    echo "PASS $1"
  else
    echo "FAIL $1 (rc=$rc, wanted $want_rc and \"$3\")"; printf '%s\n' "$out" | sed 's/^/    /'
    failures=$((failures + 1))
  fi
}

header='| Existing case | On main today | After this PR | Changed on purpose? | Test |
|---|---|---|---|---|'

body="Closes #1

## Legacy behaviour and regression

$header
| Invoice sent before the terms existed (\`payment_terms\` null) | A payer may pay part | A payer may pay part | No | \`terms.spec.ts\` \"null terms take a part\" |"
expect "one filled row passes" pass "lists 1 existing case(s)"

body="Closes #1

## Legacy behaviour and regression

<!-- one row per existing case -->

$header
|  |  |  |  |  |"
expect "the template's empty row fails" fail "table has no filled row"

body="## Legacy behaviour and regression

$header
| <existing case> | <today> | <after> | <yes or no> | <test> |
| ... | TBD | n/a | - | none |"
expect "placeholder rows fail" fail "table has no filled row"

body="## Legacy behaviour and regression

$header
| Draft invoices | Saved as typed | Saved as typed | Maybe | \`drafts.spec.ts\` case 2 |"
expect "a fourth cell that is not Yes or No does not count" fail "table has no filled row"

body="## Legacy behaviour and regression

$header
| Draft invoices | Saved as typed | Saved with the default | **Yes**, the default is new | \`drafts.spec.ts\` case 2 |"
expect "a fourth cell starting Yes in bold counts" pass "lists 1 existing case(s)"

body="## Legacy behaviour and regression

$header
| Draft invoices | Saved as typed | Saved as typed | No |  |"
expect "a row with no test does not count" fail "table has no filled row"

body="## Legacy behaviour and regression

| Existing case | On main today | After this PR |
|---|---|---|
| Draft invoices | Saved as typed | Saved as typed |"
expect "a three-column table does not count" fail "table has no filled row"

body="Closes #1

## Description

Fixes the switch."
expect "no section fails" fail "has no \"Legacy behaviour and regression\" section"

body=""
expect "an empty description fails" fail "has no \"Legacy behaviour and regression\" section"

body="Closes #1

## Variants checked

| State or case | Entry point | Test or reason |
|---|---|---|
| Held | Bank tab | case 7 |"
expect "a variants table alone does not count" fail "has no \"Legacy behaviour and regression\" section"

body="<!--
## Legacy behaviour and regression

$header
| Draft invoices | Saved as typed | Saved as typed | No | case 2 |
No existing behaviour changes: only a comment in a workflow file changes
-->"
expect "a table or line inside a comment does not count" fail "has no \"Legacy behaviour and regression\" section"

body="## Legacy behaviour and regression

$header

## Notes

$header
| Draft invoices | Saved as typed | Saved as typed | No | case 2 |"
expect "a table under a later heading does not count" fail "table has no filled row"

body="## Legacy behaviour and regression

### Invoices

$header
| Draft invoices | Saved as typed | Saved as typed | No | case 2 |
| Paid invoices | Read only | Read only | No | case 3 |"
expect "rows under a subheading of the section count" pass "lists 2 existing case(s)"

body="### legacy behavior and regressions
| Existing case | On main today | After this PR | Changed on purpose? | Test |
| :-- | :-: | --: | --- | --- |
| A recurring schedule | Generates on its day | Generates on its day | no | \`schedule.spec.ts\` |"
expect "the heading at any level, in any case and in American spelling counts" pass "lists 1 existing case(s)"

body="## Legacy behaviour and regression"$'\r\n'"| Existing case | On main today | After this PR | Changed on purpose? | Test |"$'\r\n'"|---|---|---|---|---|"$'\r\n'"| Old rows | A | B | Yes | case 1 |"
expect "a description with Windows line endings is read" pass "lists 1 existing case(s)"

body="## Legacy behaviour and regression

No existing behaviour changes: the change adds a new admin read and writes nothing."
expect "the no-change line with a reason passes" pass "says no existing behaviour changes"

body="Closes #1

**No existing behaviour changes:** only CI files change; no product code runs differently."
expect "the no-change line in bold, outside the section, passes" pass "says no existing behaviour changes"

body="- No existing behavior changes: docs only, no code path reads them"
expect "the no-change line as a list item and in American spelling passes" pass "says no existing behaviour changes"

body="## Legacy behaviour and regression

No existing behaviour changes: <why>"
expect "the template's no-change placeholder fails" fail "names no reason"

body="No existing behaviour changes:"
expect "the no-change line with nothing after it fails" fail "names no reason"

body="No existing behaviour changes: none"
expect "the no-change line with a placeholder reason fails" fail "names no reason"

body="No existing behaviour changes: refactor"
expect "the no-change line with a one-word reason fails" fail "names no reason"

body="We think no existing behaviour changes: probably fine"
expect "the no-change words inside a sentence do not count" fail "has no \"Legacy behaviour and regression\" section"

body=""
expect "warn mode warns and passes on a missing section" warn "::warning title=Legacy behaviour and regression::"
expect "fail mode prints an error" fail "::error title=Legacy behaviour and regression::"
expect "the message says what to add" fail "| Existing case | On main today | After this PR | Changed on purpose? | Test |"

template="$here/../../.github/pull_request_template.md"
body=$(cat "$template")
expect "the org template as it stands fails" fail "table has no filled row"
body=$(sed 's/^|  |  |  |  |  |$/| Old rows | A | B | No | `a.spec.ts` case 1 |/' "$template")
expect "the org template with its empty row filled passes" pass "lists 1 existing case(s)"

body=""
expect "a promotion from dev is skipped" pass "a promotion pull request" dev
expect "a promotion from staging is skipped" pass "a promotion pull request" staging
expect "a promotion from main is skipped" pass "a promotion pull request" main
expect "a release-please pull request is skipped" pass "a release-please pull request" "release-please--branches--main"
expect "a Dependabot pull request is skipped" pass "a Dependabot pull request" "dependabot/npm_and_yarn/axios-1.2.3"
expect "a branch merely named like a promotion is checked" fail "has no \"Legacy behaviour and regression\" section" dev-fix
expect "a docs branch is checked" fail "has no \"Legacy behaviour and regression\" section" docs/workflow

echo "$((cases - failures)) of $cases cases passed"
[ "$failures" = 0 ]
