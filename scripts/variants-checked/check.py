#!/usr/bin/env python3
"""Fails a pull request whose description has no filled "Variants checked" table.

A fix lists every state the changed rule's data or screen can be in (after a reload too) against every entry point that
reaches it, with the test that covers each pair or the reason it does not apply. The description carries that list under
a "Variants checked" heading, as a table: State or case | Entry point | Test or reason.

A row counts when its first three cells each hold something other than a placeholder (empty, dashes, an ellipsis, TBD,
TODO, n/a, or text in angle brackets). The header row, the separator row and anything inside an HTML comment do not count.

Skipped, with exit 0:
- a promotion pull request (head branch dev, staging or main) and a release-please pull request (head branch
  release-please--*), the ones the ticket-link check skips, and a Dependabot pull request (head branch dependabot/*),
  whose description a bot writes;
- a docs-only pull request: every changed path ends in .md or sits under docs/ (--files-from names the changed paths, one
  a line; an empty or missing list runs the check).

The Claude Code Stop hook in each app repo (.claude/hooks/variants-checked.sh) applies the same row rule; a change to the
rule here changes it there too. scripts/legacy-checked/check.py reads its table with this file's helpers (strip_comments,
cells, filled, PLACEHOLDER), so a change to them runs that check's cases too (legacy-checked-tests.yml).

Usage: PR_BODY=... check.py [--head-ref REF] [--files-from PATH]
Exit 0 when the table is there or the pull request is skipped, 1 when it is missing.
"""

import argparse
import os
import re
import sys

HEADING = re.compile(r"^(#{1,6})[ \t]+variants checked[ \t]*#*[ \t]*$", re.IGNORECASE)
ANY_HEADING = re.compile(r"^(#{1,6})[ \t]+\S")
SEPARATOR_CELL = re.compile(r"^:?-+:?$")
PLACEHOLDER = re.compile(r"^(?:-+|—+|–+|…|\.{2,}|tbd|todo|n/?a|none|<[^>]*>)$", re.IGNORECASE)
PROMOTION_HEADS = {"dev", "staging", "main"}


def strip_comments(body: str) -> str:
    return re.sub(r"<!--.*?-->", "", body, flags=re.DOTALL)


def section(body: str) -> list:
    """The lines under the first "Variants checked" heading, up to the next heading of the same or a higher level."""
    lines = strip_comments(body).replace("\r\n", "\n").split("\n")
    for i, line in enumerate(lines):
        match = HEADING.match(line.strip())
        if not match:
            continue
        level = len(match.group(1))
        out = []
        for rest in lines[i + 1:]:
            other = ANY_HEADING.match(rest.strip())
            if other and len(other.group(1)) <= level:
                break
            out.append(rest)
        return out
    return []


def cells(line: str) -> list:
    text = line.strip()
    if not text.startswith("|"):
        return []
    text = text[1:]
    if text.endswith("|"):
        text = text[:-1]
    return [cell.strip() for cell in re.split(r"(?<!\\)\|", text)]


def filled(cell: str) -> bool:
    text = re.sub(r"[`*_~]", "", cell).strip()
    return bool(text) and not PLACEHOLDER.match(text)


def filled_rows(body: str) -> list:
    rows = []
    seen_header = False
    for line in section(body):
        row = cells(line)
        if not row:
            continue
        if all(SEPARATOR_CELL.match(cell) for cell in row if cell):
            continue
        if not seen_header:
            seen_header = True
            continue
        if len(row) >= 3 and all(filled(cell) for cell in row[:3]):
            rows.append(row)
    return rows


def has_heading(body: str) -> bool:
    return any(HEADING.match(line.strip()) for line in strip_comments(body).split("\n"))


def docs_only(paths: list) -> bool:
    return bool(paths) and all(p.endswith(".md") or p.startswith("docs/") for p in paths)


def skip_reason(head_ref: str, paths: list) -> str:
    if head_ref in PROMOTION_HEADS:
        return "a promotion pull request"
    if head_ref.startswith("release-please--"):
        return "a release-please pull request"
    if head_ref.startswith("dependabot/"):
        return "a Dependabot pull request"
    if docs_only(paths):
        return "a docs-only pull request"
    return ""


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--head-ref", default="")
    parser.add_argument("--files-from", default="")
    args = parser.parse_args()

    paths = []
    if args.files_from and os.path.exists(args.files_from):
        with open(args.files_from, encoding="utf-8") as handle:
            paths = [line.strip() for line in handle if line.strip()]

    reason = skip_reason(args.head_ref, paths)
    if reason:
        print(f"Skipped: {reason}.")
        return 0

    body = os.environ.get("PR_BODY") or ""
    rows = filled_rows(body)
    if rows:
        print(f"The description lists {len(rows)} variant(s) checked.")
        return 0
    if has_heading(body):
        problem = "The \"Variants checked\" table has no filled row."
    else:
        problem = "The description has no \"Variants checked\" section."
    print(
        f"::error title=Variants checked::{problem} Add one row per state of the changed rule's data or screen "
        "(after a reload too) and per entry point that reaches it (each button, link, route, job or caller), with the "
        "test that covers it or why it does not apply: | State or case | Entry point | Test or reason |."
    )
    return 1


if __name__ == "__main__":
    sys.exit(main())
