#!/usr/bin/env python3
"""Looks for the "Legacy behaviour and regression" section in a pull request description.

A change can alter what records and customers already live get: old rows, null or default values, drafts, earlier API
clients, payments in flight, recurring jobs. The description says so under a "Legacy behaviour and regression" heading,
as a table: Existing case | On main today | After this PR | Changed on purpose? | Test.

The description passes when either:
- the section's table has a filled row: its first five cells each hold something other than a placeholder (empty, dashes,
  an ellipsis, TBD, TODO, n/a, none, or text in angle brackets), and its fourth cell starts with "Yes" or "No"; or
- a line anywhere in the description reads "No existing behaviour changes: <reason>" (or "behavior"), whose reason is at
  least three words and not a placeholder.
The header row, the separator row and anything inside an HTML comment do not count. The table and cell rules are the
variants checked check's (scripts/variants-checked/check.py), loaded from beside this directory.

Skipped, with exit 0: a promotion pull request (head branch dev, staging or main), a release-please pull request (head
branch release-please--*) and a Dependabot pull request (head branch dependabot/*). A docs-only pull request is checked:
a doc can change what a person does with live records, and "No existing behaviour changes: <reason>" answers for one that
does not.

--mode warn prints a warning and exits 0 when the section is missing; --mode fail prints an error and exits 1.
.github/workflows/pr-legacy-checked.yml sets the mode for every repo.

Usage: PR_BODY=... check.py [--head-ref REF] [--mode warn|fail]
"""

import argparse
import importlib.util
import os
import re
import sys

# Loading the variants check would otherwise leave a __pycache__ beside it.
sys.dont_write_bytecode = True
_HERE = os.path.dirname(os.path.abspath(__file__))
_spec = importlib.util.spec_from_file_location(
    "variants_checked", os.path.join(_HERE, "..", "variants-checked", "check.py")
)
variants = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(variants)

HEADING = re.compile(r"^(#{1,6})[ \t]+legacy behaviou?r and regressions?[ \t]*#*[ \t]*$", re.IGNORECASE)
NO_CHANGE = re.compile(
    r"^[ \t]*(?:[-*+][ \t]+)?[`*_~]*no existing behaviou?r changes?[`*_~]*[ \t]*:[ \t]*(.*)$", re.IGNORECASE
)
ON_PURPOSE = re.compile(r"^(?:yes|no)\b", re.IGNORECASE)
COLUMNS = 5
SKIPPED_HEADS = {"dev", "staging", "main"}
WANTED = (
    "Add a \"## Legacy behaviour and regression\" section with one row per existing case the change touches (old rows, "
    "null or default values, drafts, earlier API clients, payments in flight, recurring jobs): "
    "| Existing case | On main today | After this PR | Changed on purpose? | Test |, the fourth cell Yes or No. "
    "When nothing already live changes, write one line instead: \"No existing behaviour changes: <reason>\", naming the "
    "reason."
)


def section(body: str) -> list:
    """The lines under the first "Legacy behaviour and regression" heading, up to the next heading of the same or a higher
    level."""
    lines = variants.strip_comments(body).replace("\r\n", "\n").split("\n")
    for i, line in enumerate(lines):
        match = HEADING.match(line.strip())
        if not match:
            continue
        level = len(match.group(1))
        out = []
        for rest in lines[i + 1:]:
            other = variants.ANY_HEADING.match(rest.strip())
            if other and len(other.group(1)) <= level:
                break
            out.append(rest)
        return out
    return []


def has_heading(body: str) -> bool:
    return any(HEADING.match(line.strip()) for line in variants.strip_comments(body).replace("\r\n", "\n").split("\n"))


def row_filled(row: list) -> bool:
    if len(row) < COLUMNS or not all(variants.filled(cell) for cell in row[:COLUMNS]):
        return False
    return bool(ON_PURPOSE.match(re.sub(r"[`*_~]", "", row[3]).strip()))


def filled_rows(body: str) -> list:
    rows = []
    seen_header = False
    for line in section(body):
        row = variants.cells(line)
        if not row:
            continue
        if all(variants.SEPARATOR_CELL.match(cell) for cell in row if cell):
            continue
        if not seen_header:
            seen_header = True
            continue
        if row_filled(row):
            rows.append(row)
    return rows


def no_change_reason(body: str) -> str:
    """The reason on a "No existing behaviour changes:" line, when one names a reason; otherwise an empty string."""
    for line in variants.strip_comments(body).replace("\r\n", "\n").split("\n"):
        match = NO_CHANGE.match(line)
        if not match:
            continue
        reason = re.sub(r"[`*_~]", "", match.group(1)).strip().rstrip(".").strip()
        if reason and not variants.PLACEHOLDER.match(reason) and len(re.findall(r"[A-Za-z0-9]+", reason)) >= 3:
            return reason
    return ""


def skip_reason(head_ref: str) -> str:
    if head_ref in SKIPPED_HEADS:
        return "a promotion pull request"
    if head_ref.startswith("release-please--"):
        return "a release-please pull request"
    if head_ref.startswith("dependabot/"):
        return "a Dependabot pull request"
    return ""


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--head-ref", default="")
    parser.add_argument("--mode", choices=("warn", "fail"), default="fail")
    args = parser.parse_args()

    reason = skip_reason(args.head_ref)
    if reason:
        print(f"Skipped: {reason}.")
        return 0

    body = os.environ.get("PR_BODY") or ""
    rows = filled_rows(body)
    if rows:
        print(f"The description lists {len(rows)} existing case(s) under \"Legacy behaviour and regression\".")
        return 0
    if no_change_reason(body):
        print("The description says no existing behaviour changes, and why.")
        return 0

    lines = variants.strip_comments(body).replace("\r\n", "\n").split("\n")
    if any(NO_CHANGE.match(line) for line in lines):
        problem = "The \"No existing behaviour changes:\" line names no reason."
    elif has_heading(body):
        problem = "The \"Legacy behaviour and regression\" table has no filled row."
    else:
        problem = "The description has no \"Legacy behaviour and regression\" section."
    level = "error" if args.mode == "fail" else "warning"
    print(f"::{level} title=Legacy behaviour and regression::{problem} {WANTED}")
    return 1 if args.mode == "fail" else 0


if __name__ == "__main__":
    sys.exit(main())
