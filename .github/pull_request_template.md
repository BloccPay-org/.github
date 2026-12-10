Closes #

<!--
Put the number of the ticket this pull request finishes after "Closes #", one line per ticket.
For a ticket in another repo, write: Closes BloccPay-org/<repo>#<number>
When this merges into dev, the board moves the ticket to Testing/QA; whoever verifies the change sets Done.
Promotion pull requests (dev to staging, staging to main) name no ticket.
-->

## Variants checked

<!--
Required: the "PR variants checked" check fails without one filled row. Promotion, release-please, Dependabot and
docs-only pull requests are skipped.
One row per state the changed rule's data or screen can be in (after a reload too) and per entry point that reaches it
(each button, link, tab, route, job or caller), found by searching for every other caller of the same rule. Name the
test that covers the row, or say in one line why it does not apply. Replace the empty row below.
-->

| State or case | Entry point | Test or reason |
|---|---|---|
|  |  |  |

## Legacy behaviour and regression

<!--
Required: the "PR legacy checked" check looks for one filled row, or the one line below. Promotion, release-please and
Dependabot pull requests are skipped; a docs-only pull request is not.
One row per record or customer already live that the change touches: old rows, null or default values, drafts, earlier
API clients, payments in flight, recurring jobs. Read what origin/main does for each today, and pin it with a test that
passes before the change. "Changed on purpose?" starts with Yes or No. Replace the empty row below.
When nothing already live behaves differently, delete the table and write instead, with the reason:
No existing behaviour changes: <reason>
-->

| Existing case | On main today | After this PR | Changed on purpose? | Test |
|---|---|---|---|---|
|  |  |  |  |  |
