#!/usr/bin/env python3
"""Infer the exact download count of a Connect IQ app from device share percentages.

The Connect IQ developer dashboard only shows rounded per-device percentages
(e.g. "33.3%") plus a coarse public badge (e.g. "10+" or "100+"). Because each
percentage must equal k_i / N for some integer install count k_i, we can search
for the smallest integer total N that is consistent with every reported value.

Usage examples:
    python scripts/garmin_downloads_calc.py 50 25 25
    python scripts/garmin_downloads_calc.py 33.3 33.3 33.3 --min-downloads 1
    python scripts/garmin_downloads_calc.py --json '{"fr165": 60, "fr265": 40}' --min-downloads 10
    python scripts/garmin_downloads_calc.py --json-file stats.json

JSON input may be either a list of numbers, a list of {"device": ..., "percentage": ...}
objects, or a {"device_name": percentage} mapping. A JSON object may also be wrapped as
{"min_downloads": 10, "devices": <any of the above>}.
"""

from __future__ import annotations

import argparse
import json
import sys
from typing import List, Optional, Sequence, Tuple

MAX_CANDIDATE = 100_000
FULL_COVERAGE_THRESHOLD = 99.5
DEFAULT_EXTRA_RESULTS = 2


def decimal_places(text: str) -> int:
    """Return the number of decimal digits in a textual percentage like '12.50'."""
    text = text.strip().rstrip("%")
    if "e" in text.lower():
        # Fall back to a normalized representation for scientific notation.
        text = format(float(text), "f").rstrip("0")
    if "." not in text:
        return 0
    return len(text.split(".", 1)[1])


def parse_entries(raw: object) -> List[Tuple[str, str]]:
    """Normalize JSON input into a list of (device_name, percentage_text) tuples."""
    entries: List[Tuple[str, str]] = []
    if isinstance(raw, dict):
        for name, value in raw.items():
            entries.append((str(name), str(value)))
    elif isinstance(raw, list):
        for index, item in enumerate(raw, start=1):
            if isinstance(item, dict):
                name = item.get("device") or item.get("device_name") or item.get("name") or f"Device {index}"
                value = item.get("percentage", item.get("percent", item.get("share")))
                if value is None:
                    raise ValueError(f"Entry {index} has no 'percentage' field: {item}")
                entries.append((str(name), str(value)))
            elif isinstance(item, (list, tuple)) and len(item) == 2:
                entries.append((str(item[0]), str(item[1])))
            else:
                entries.append((f"Device {index}", str(item)))
    else:
        raise ValueError("Unsupported JSON structure for device percentages.")
    return entries


def check_candidate(n: int, percentages: Sequence[float], tolerances: Sequence[float],
                    require_exact_sum: bool) -> Optional[List[int]]:
    """Return per-device install counts if N is consistent with all percentages, else None."""
    counts: List[int] = []
    for p, tol in zip(percentages, tolerances):
        k = round(n * p / 100.0)
        if k < 1:
            return None
        if abs((100.0 * k / n) - p) > tol:
            return None
        counts.append(k)
    total = sum(counts)
    if require_exact_sum:
        if total != n:
            return None
    elif total > n:
        return None
    return counts


def find_solutions(percent_texts: Sequence[str], min_downloads: int = 0,
                   max_candidate: int = MAX_CANDIDATE,
                   limit: int = 1 + DEFAULT_EXTRA_RESULTS) -> List[Tuple[int, List[int]]]:
    """Search for the smallest valid totals N (up to `limit` results)."""
    percentages = [float(t.strip().rstrip("%")) for t in percent_texts]
    tolerances = [0.5 * (10 ** -decimal_places(t)) + 1e-6 for t in percent_texts]
    require_exact_sum = sum(percentages) >= FULL_COVERAGE_THRESHOLD

    solutions: List[Tuple[int, List[int]]] = []
    for n in range(max(1, min_downloads), max_candidate + 1):
        counts = check_candidate(n, percentages, tolerances, require_exact_sum)
        if counts is not None:
            solutions.append((n, counts))
            if len(solutions) >= limit:
                break
    return solutions


def print_report(entries: Sequence[Tuple[str, str]], min_downloads: int,
                 solutions: Sequence[Tuple[int, List[int]]]) -> None:
    """Print the exact total, reference alternatives and a per-device breakdown table."""
    pct_sum = sum(float(p.rstrip("%")) for _, p in entries)
    print(f"Devices: {len(entries)} | Sum of percentages: {pct_sum:.2f}% | "
          f"Minimum downloads floor: {max(1, min_downloads)}")
    mode = "sum(k_i) == N" if pct_sum >= FULL_COVERAGE_THRESHOLD else "sum(k_i) <= N"
    print(f"Constraint mode: {mode}")

    if not solutions:
        print(f"No consistent integer total found up to {MAX_CANDIDATE:,}.")
        return

    best_n, best_counts = solutions[0]
    print(f"\nExact download count (smallest valid N): {best_n}")
    others = [str(n) for n, _ in solutions[1:]]
    print(f"Next valid totals (reference): {', '.join(others) if others else 'none found'}")

    name_width = max(len("Device"), *(len(name) for name, _ in entries))
    header = f"{'Device':<{name_width}}  {'Reported %':>10}  {'Installs':>8}  {'Exact %':>8}"
    print("\n" + header)
    print("-" * len(header))
    for (name, pct), k in zip(entries, best_counts):
        print(f"{name:<{name_width}}  {pct.rstrip('%') + '%':>10}  {k:>8}  {100.0 * k / best_n:>7.2f}%")
    print("-" * len(header))
    print(f"{'TOTAL':<{name_width}}  {pct_sum:>9.2f}%  {sum(best_counts):>8}  (N = {best_n})")


def build_parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(
        description="Compute the exact Connect IQ download count from device share percentages.")
    parser.add_argument("percentages", nargs="*",
                        help="Device share percentages, e.g. 45.5 30 24.5 (a trailing '%%' is allowed).")
    parser.add_argument("--json", dest="json_text", help="Inline JSON with device percentages.")
    parser.add_argument("--json-file", help="Path to a JSON file with device percentages ('-' for stdin).")
    parser.add_argument("--min-downloads", type=int, default=None,
                        help="Lower bound from the public badge (e.g. 10 or 100).")
    parser.add_argument("--max", type=int, default=MAX_CANDIDATE,
                        help=f"Upper search bound for N (default: {MAX_CANDIDATE:,}).")
    return parser


def main(argv: Optional[Sequence[str]] = None) -> int:
    args = build_parser().parse_args(argv)
    min_downloads = args.min_downloads
    raw = None
    if args.json_file:
        with (sys.stdin if args.json_file == "-" else open(args.json_file, encoding="utf-8")) as fh:
            raw = json.load(fh)
    elif args.json_text:
        raw = json.loads(args.json_text)

    if raw is not None:
        if isinstance(raw, dict) and "devices" in raw:
            if min_downloads is None and raw.get("min_downloads") is not None:
                min_downloads = int(raw["min_downloads"])
            raw = raw["devices"]
        entries = parse_entries(raw)
    else:
        entries = [(f"Device {i}", p) for i, p in enumerate(args.percentages, start=1)]

    if not entries:
        print("Error: provide at least one percentage (positional args, --json or --json-file).",
              file=sys.stderr)
        return 2

    min_downloads = min_downloads or 0
    solutions = find_solutions([p for _, p in entries], min_downloads, args.max)
    print_report(entries, min_downloads, solutions)
    return 0 if solutions else 1


if __name__ == "__main__":
    sys.exit(main())
