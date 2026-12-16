"""Summarize Swift Testing xUnit and SwiftPM line coverage for GitHub Actions."""

import json
from pathlib import Path
import sys
import xml.etree.ElementTree as ET

tests = ET.parse(sys.argv[1]).findall(".//testcase")
ran = sum(case.find("skipped") is None for case in tests)
if not ran:
    sys.exit("No Swift tests ran")
print(f"## Swift Testing · {ran} tests run\n")
print("| Component | Lines covered | Coverage |")
print("| --- | ---: | ---: |")

components = {"VoidSweepCore": [], "SweepModel": [], "SwiftUI and app entry": []}
for target in json.loads(Path(sys.argv[2]).read_text())["data"]:
    for file in target["files"]:
        path = Path(file["filename"])
        if path.parent.name == "VoidSweepCore":
            component = "VoidSweepCore"
        elif path.parent.name == "VoidSweep":
            component = "SweepModel" if path.name == "SweepModel.swift" else "SwiftUI and app entry"
        else:
            continue
        components[component].append(file["summary"]["lines"])

for name, files in components.items():
    total = sum(f["count"] for f in files)
    covered = sum(f["covered"] for f in files)
    if not total:
        sys.exit(f"No coverage data for {name}")
    print(f"| {name} | {covered}/{total} | {covered / total:.1%} |")
