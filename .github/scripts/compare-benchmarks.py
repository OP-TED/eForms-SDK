#!/usr/bin/env python3
"""Compare the Schematron benchmark of a change with the benchmark of a reference.

Each side is given as one or more JMH result files (jmh-result.json), one per benchmark run.
For each notice, the measured iterations of all runs of a side are pooled and their median is
taken. The ratio is the median of the change divided by the median of the reference.

The comparison is written as a Markdown table to standard output, and to the file named by
GITHUB_STEP_SUMMARY when that variable is set. The script ends with exit code 1 when the change
is slower than the reference by more than the margin for any notice, and when a result file is
unusable: empty, without measured iterations, or without a notice that other runs measured.
"""

import argparse
import json
import os
import statistics
import sys


def read_run(file):
    """Return {notice: [seconds of each measured iteration]} from one JMH result file.

    JMH ends with exit code 0 and writes an empty list when a benchmark fails, so a file without
    results, or a result without measured iterations, is rejected here.
    """
    with open(file, encoding="utf-8") as stream:
        results = json.load(stream)
    if not results:
        sys.exit(f"{file}: no benchmark results; the benchmark run failed")
    run = {}
    for result in results:
        notice = result["params"]["noticeFilename"]
        metric = result["primaryMetric"]
        if metric["scoreUnit"] != "s/op":
            sys.exit(f"{file}: unexpected unit {metric['scoreUnit']} for {notice}")
        run[notice] = [seconds for fork in metric["rawData"] for seconds in fork]
        if not run[notice]:
            sys.exit(f"{file}: no measured iterations for {notice}")
    return run


def pool(runs):
    """Return {notice: [seconds of the measured iterations of all the given runs]}."""
    iterations = {}
    for run in runs:
        for notice, seconds in run.items():
            iterations.setdefault(notice, []).extend(seconds)
    return iterations


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--margin", type=float, required=True,
                        help="largest slowdown accepted, in percent (10 accepts a ratio up to 1.10)")
    parser.add_argument("--reference", nargs="+", required=True, help="JMH result files of the reference")
    parser.add_argument("--change", nargs="+", required=True, help="JMH result files of the change")
    parser.add_argument("--reference-name", default="reference", help="name of the reference in the table")
    args = parser.parse_args()

    runs = {file: read_run(file) for file in args.reference + args.change}
    notices = sorted(set().union(*runs.values()))
    for file, run in runs.items():
        missing = [notice for notice in notices if notice not in run]
        if missing:
            sys.exit(f"{file}: no result for {', '.join(missing)}, which other runs measured")
    reference = pool(runs[file] for file in args.reference)
    change = pool(runs[file] for file in args.change)
    limit = 1 + args.margin / 100

    lines = [
        f"### Schematron benchmark: change compared with {args.reference_name}",
        "",
        f"Median of the measured iterations of each side. The change fails when it is more than "
        f"{args.margin:g}% slower than the reference (ratio above {limit:.2f}).",
        "",
        "| Notice | Reference (s) | Change (s) | Ratio | Verdict |",
        "|---|---:|---:|---:|---|",
    ]
    failed = False
    for notice in notices:
        reference_median = statistics.median(reference[notice])
        change_median = statistics.median(change[notice])
        ratio = change_median / reference_median
        verdict = "slower than allowed" if ratio > limit else "ok"
        failed = failed or ratio > limit
        lines.append(f"| {notice} | {reference_median:.2f} | {change_median:.2f} | {ratio:.2f} | {verdict} |")

    table = "\n".join(lines) + "\n"
    print(table)
    summary = os.environ.get("GITHUB_STEP_SUMMARY")
    if summary:
        with open(summary, "a", encoding="utf-8") as stream:
            stream.write(table)
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
