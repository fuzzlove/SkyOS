#!/usr/bin/env python3
"""
Dev-only Design Reference Parser for NewOS.

This tool reads a local IPSW zip or extracted IPSW directory supplied by a
developer and emits observations for layout research. It never extracts or
copies Apple-owned assets into the repo or app bundle.
"""

from __future__ import annotations

import argparse
import json
import plistlib
import re
import sys
import zipfile
from pathlib import Path

BLOCKED_EXTENSIONS = {
    ".png", ".jpg", ".jpeg", ".heic", ".aif", ".aiff", ".caf", ".m4a",
    ".ttf", ".otf", ".dylib", ".framework", ".appex", ".app", ".car",
    ".strings", ".storyboardc", ".nib", ".metallib"
}


def iter_names(source: Path) -> list[str]:
    if source.is_file() and zipfile.is_zipfile(source):
        with zipfile.ZipFile(source) as archive:
            return archive.namelist()
    if source.is_dir():
        return [str(path.relative_to(source)) for path in source.rglob("*")]
    raise SystemExit(f"Unsupported source: {source}")


def read_plist_if_allowed(source: Path, relative_name: str):
    if not source.is_dir() or Path(relative_name).suffix != ".plist":
        return None
    path = source / relative_name
    try:
        with path.open("rb") as handle:
            return plistlib.load(handle)
    except Exception:
        return None


def classify_paths(names: list[str]) -> dict:
    app_names = sorted({
        Path(name).stem
        for name in names
        if name.endswith(".app") and "/Applications/" in f"/{name}"
    })
    path_patterns = sorted({
        pattern
        for pattern in [
            "/Applications",
            "/System/Library",
            "/Library",
            "/var/mobile",
            "/private/var",
            "/usr/lib",
            "/bin",
            "/sbin",
        ]
        if any(pattern.strip("/") in name for name in names)
    })
    settings_candidates = sorted({
        Path(name).stem
        for name in names
        if "Preference" in name or "Settings" in name
    })[:200]
    springboard_notes = sorted({
        note
        for note in [
            "SpringBoard bundle present" if any("SpringBoard.app" in name for name in names) else "",
            "Icon layout databases observed" if any("IconState" in name for name in names) else "",
            "Control Center resources observed" if any("ControlCenter" in name for name in names) else "",
        ]
        if note
    })
    return {
        "appNames": app_names[:200],
        "filesystemPathPatterns": path_patterns,
        "settingsSectionCandidates": settings_candidates,
        "springBoardLayoutNotes": springboard_notes,
    }


def version_metadata(source: Path, names: list[str]) -> dict:
    metadata = {
        "sourceName": source.name,
        "buildTrain": None,
        "productVersion": None,
        "buildVersion": None,
    }
    for name in names:
        if not name.endswith("SystemVersion.plist"):
            continue
        plist = read_plist_if_allowed(source, name)
        if isinstance(plist, dict):
            metadata["buildTrain"] = plist.get("BuildTrain")
            metadata["productVersion"] = plist.get("ProductVersion")
            metadata["buildVersion"] = plist.get("ProductBuildVersion")
            break
    return metadata


def blocked_copy_scan(output: Path) -> None:
    if not output.exists():
        return
    copied = [
        str(path)
        for path in output.parent.rglob("*")
        if path.is_file() and path.suffix.lower() in BLOCKED_EXTENSIONS
    ]
    if copied:
        raise SystemExit(
            "Blocked: proprietary-looking asset files are present near the report output:\n"
            + "\n".join(copied[:50])
        )


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("source", type=Path, help="Local IPSW zip or extracted IPSW directory")
    parser.add_argument("--output", type=Path, required=True, help="JSON report path")
    args = parser.parse_args()

    names = iter_names(args.source)
    report = {
        "policy": "Observations only. Do not copy, extract, redistribute, embed, or ship Apple assets.",
        "metadata": version_metadata(args.source, names),
        "observations": classify_paths(names),
        "blockedAssetExtensions": sorted(BLOCKED_EXTENSIONS),
        "sampledPathNames": sorted(name for name in names if re.search(r"(Applications|System/Library|Preference|SpringBoard)", name))[:300],
    }

    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(report, indent=2, sort_keys=True), encoding="utf-8")
    blocked_copy_scan(args.output)
    print(f"Wrote observation-only report: {args.output}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
