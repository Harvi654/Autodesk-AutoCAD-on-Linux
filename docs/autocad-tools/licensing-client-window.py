#!/usr/bin/env python3
"""Summarize known Autodesk log events around an existing trace marker."""

import argparse
from collections import Counter
from datetime import datetime, timedelta, timezone
from pathlib import Path
import re


STAMP = re.compile(r"(?:(\d{4}-\d\d-\d\d)[T ])?(\d\d:\d\d:\d\d(?:[.,]\d+)?)"
                   r"(Z|[+-]\d\d:?\d\d)?")
PROCESS = re.compile(r"\[(acad|AdskLicensingAgent|AdskIdentityManager)[:\]]", re.I)
OPERATION = re.compile(r"\b(IsLoggedIn|IsLoginValid|HeartBeat|GetServer|GetLicense|"
                       r"CheckIn|CheckOut|LicenseWorkflowData)\b", re.I)
STAGE = re.compile(r"\b(sending request|finished request|request\s+(?:received|finished)|succeeded|"
                   r"timed? out|timeout|deadline exceeded|disconnect(?:ed|ion|ing)?|"
                   r"connection lost|refused|unavailable|expired|denied|failed|error)\b", re.I)
SDK_SITE = re.compile(r"\b(AdlSdk[A-Za-z]{0,32}\.cpp:\d{1,5})\b")
TIMEOUT_SETTING = re.compile(r"\b(?:with\s+\d+(?:\s*ms|\s*s)\s+timeout|timeout duration)\b", re.I)
LOGIN_RESULT = re.compile(r'"(?:IsLoggedIn|IsLoginValid)"\s*:\s*(true|false)\b', re.I)


def event_offset(match, marker):
    day, time, zone = match.groups()
    stamp = f"T{time.replace(',', '.')}{zone or ''}"
    try:
        if zone:
            return (datetime.fromisoformat((day or marker.date().isoformat()) + stamp) - marker).total_seconds()
        offsets = []
        for tz in dict.fromkeys((marker.tzinfo, timezone.utc)):
            local_marker = marker.astimezone(tz)
            date = day or local_marker.date().isoformat()
            value = datetime.fromisoformat(date + stamp).replace(tzinfo=tz)
            days = (-1, 0, 1) if day is None else (0,)
            offsets.extend((value + timedelta(days=n) - marker).total_seconds() for n in days)
        return min(offsets, key=abs)
    except ValueError:
        return None


def summarize(kind, paths, marker):
    counts, events = Counter(), []
    for path in paths:
        with path.open(encoding="utf-8", errors="replace") as stream:
            for line in stream:
                stamp = STAMP.search(line[:100])
                delta = event_offset(stamp, marker) if stamp else None
                if delta is None or not -90 <= delta <= 8:
                    continue
                counts["in_window"] += 1
                detail = line[stamp.end():]
                proc = PROCESS.search(detail)
                op = OPERATION.search(detail)
                status_text = detail[:op.start()] + detail[op.end():] if op else detail
                tags = {"_".join(match[0].lower().split())
                        for match in STAGE.finditer(TIMEOUT_SETTING.sub("", status_text))}
                if op and op[1].lower() in ("isloggedin", "isloginvalid") and (answer := LOGIN_RESULT.search(detail)):
                    tags.add(f"result_{answer[1].lower()}")
                site = SDK_SITE.search(detail) if kind == "sdk" else None
                if not (op or tags or site):
                    continue
                counts["matched"] += 1
                events.append((delta, proc[1].lower() if proc else "unknown",
                               op[1].lower() if op else "-", ",".join(sorted(tags)) or "-",
                               site[1] if site else "-"))
    print(f"{kind} files={len(paths)} window_entries={counts['in_window']} matched={counts['matched']}")
    for delta, proc, op, tags, site in sorted(set(events))[-18:]:
        print(f"  {delta:+7.2f}s process={proc} operation={op} markers={tags} site={site}")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("trace_directory", type=Path)
    run = parser.parse_args().trace_directory.resolve(strict=True)
    marker = datetime.fromisoformat((run / "marker-time.txt").read_text().strip())
    if marker.tzinfo is None:
        parser.error("trace marker requires a time-zone offset")
    drive = run.parent / "candidate-prefix/drive_c"
    if not drive.is_dir():
        parser.error("candidate-prefix/drive_c was not found beside the trace directory")
    groups = {
        "identity": ("users/*/AppData/Local/Autodesk/Identity Services/Log/IdServices*.log",),
        "sdk": ("users/*/AppData/Local/Autodesk/Logs/AdlSdk*.log", "ProgramData/Autodesk/Adlm/AdlSdk*.log"),
        "service": ("ProgramData/Autodesk/AdskLicensingService/Log/AdskLicensingService*.log",),
    }
    for kind, patterns in groups.items():
        paths = sorted({p.resolve() for pattern in patterns for p in drive.glob(pattern) if p.is_file()})
        summarize(kind, paths, marker)


if __name__ == "__main__":
    main()
