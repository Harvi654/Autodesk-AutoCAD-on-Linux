#!/usr/bin/env python3
"""Summarize known Autodesk log events around an existing trace marker."""

import argparse
from collections import Counter
from datetime import datetime, timedelta, timezone
from pathlib import Path
import re
import time


STAMP = re.compile(r"(?:(\d{4}-\d\d-\d\d)[T ])?(\d\d:\d\d:\d\d(?:[.,]\d+)?)"
                   r"(Z|[+-]\d\d:?\d\d)?")
PROCESS = re.compile(r"\[(acad|AdskLicensingAgent|AdskIdentityManager)[:\]]", re.I)
OPERATION = re.compile(r"\b(IsLoggedIn|IsLoginValid|HeartBeat|GetServer|GetLicense|"
                       r"CheckIn|CheckOut|LicenseWorkflowData)\b", re.I)
STAGE = re.compile(r"\b(sending request|finished request|request\s+(?:received|finished)|succeeded|"
                   r"timed? out|timeout|deadline exceeded|disconnect(?:ed|ion|ing)?|"
                   r"connection lost|connection reset|already disconnecting|broken pipe|"
                   r"pipe not connected|operation aborted|end of file|read failed|write failed|"
                   r"refused|unavailable|expired|denied|failed|error)\b", re.I)
SDK_SITE = re.compile(r"\b((?:AdlSdk[A-Za-z]{0,32}|easywsclient)\.cpp:\d{1,5})\b", re.I)
TIMEOUT_SETTING = re.compile(r"\b(?:with\s+\d+(?:\s*ms|\s*s)\s+timeout|timeout duration)\b", re.I)
LOGIN_RESULT = re.compile(r'"(?:IsLoggedIn|IsLoginValid)"\s*:\s*(true|false)\b', re.I)
DIALOG_TICK = re.compile(r"^\s*(\d+\.\d{3}):[0-9a-f]+:[0-9a-f]+:trace:taskdialog:"
                         r"trace_licensing_frame licensing_dialog caller=0\b", re.I)


def acad_log(run, marker):
    logs = sorted(run.glob("acad-*.log"))
    if len(logs) != 1:
        return None
    try:
        start = datetime.strptime(logs[0].stem, "acad-%Y%m%d-%H%M%S").replace(tzinfo=marker.tzinfo)
    except ValueError:
        return None
    return logs[0], start


def dialog_offset(log, marker):
    if log is None or not hasattr(time, "CLOCK_BOOTTIME"):
        return None
    path, start = log
    try:
        with path.open(encoding="utf-8", errors="replace") as stream:
            ticks = {float(match[1]) for line in stream if (match := DIALOG_TICK.match(line))}
        before = time.time()
        elapsed = time.clock_gettime(time.CLOCK_BOOTTIME)
        after = time.time()
    except (OSError, ValueError):
        return None
    boot = (before + after) / 2 - elapsed
    if len(ticks) != 1 or not 0 <= after - before <= 0.1:
        return None
    if not boot <= start.timestamp() <= marker.timestamp() <= after:
        return None
    # Wine logs the low 32 bits of NtGetTickCount in seconds.milliseconds.
    period = 2**32 / 1000
    delta = (ticks.pop() - (marker.timestamp() - boot) + period / 2) % period - period / 2
    return delta if (start - marker).total_seconds() - 1 <= delta <= 1 else None


def event_offset(match, marker):
    day, clock, zone = match.groups()
    stamp = f"T{clock.replace(',', '.')}{zone or ''}"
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


def print_identity_history(events, reference):
    groups = {
        "acad_login_valid_true": ("acad", "isloginvalid", "result_true"),
        "agent_heartbeat_finished": ("adsklicensingagent", "heartbeat", "finished_request"),
        "acad_disconnecting": ("acad", "-", "disconnecting"),
        "agent_disconnecting": ("adsklicensingagent", "-", "disconnecting"),
        "identity_end_of_file": ("adskidentitymanager", "-", "end_of_file"),
    }
    for name, (process, operation, tag) in groups.items():
        offsets = sorted({delta - reference for delta, proc, op, tags, _ in events
                          if proc == process and op == operation and tag in tags.split(",")})
        earlier = [delta for delta in offsets if delta < -10]
        near = [delta for delta in offsets if delta >= -10]
        last_earlier = ",".join(f"{delta:+.2f}s" for delta in earlier[-4:]) or "-"
        last_near = ",".join(f"{delta:+.2f}s" for delta in near[-4:]) or "-"
        print(f"event={name} earlier={len(earlier)} last_earlier={last_earlier} "
              f"last_10s={len(near)} recent={last_near}")


def summarize(kind, paths, marker, dialog, *, start=-90, end=8, identity_history=False, sdk_activity=False):
    counts, events = Counter(), []
    activity = []
    for index, path in enumerate(paths, 1):
        file_counts, last_before, first_after = Counter(), None, None
        with path.open(encoding="utf-8", errors="replace") as stream:
            for line in stream:
                stamp = STAMP.search(line[:100])
                delta = event_offset(stamp, marker) if stamp else None
                if delta is None:
                    continue
                counts["timestamped"] += 1
                if sdk_activity and start <= delta <= end + 15:
                    relative = delta - end
                    if relative <= 0:
                        last_before = max(last_before, relative) if last_before is not None else relative
                        if relative >= -30:
                            file_counts["last_30s"] += 1
                    else:
                        first_after = min(first_after, relative) if first_after is not None else relative
                        file_counts["next_15s"] += 1
                if not start <= delta <= end:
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
        if sdk_activity:
            before = "-" if last_before is None else f"{last_before:+.2f}s"
            after = "-" if first_after is None else f"{first_after:+.2f}s"
            activity.append(f"sdk_activity file={index} last_before={before} last_30s={file_counts['last_30s']} "
                            f"first_after={after} next_15s={file_counts['next_15s']}")
    print(f"{kind} files={len(paths)} window_entries={counts['in_window']} matched={counts['matched']}")
    if kind == "sdk":
        print(f"sdk_timestamped_entries={counts['timestamped']}")
    if sdk_activity:
        print(f"sdk_activity_reference={'dialog_estimate' if dialog is not None else 'enter_marker'}")
        for row in activity:
            print(row)
    if identity_history:
        print(f"history_reference={'dialog_estimate' if dialog is not None else 'enter_marker'}")
        print_identity_history(events, end)
        return
    for delta, proc, op, tags, site in sorted(set(events))[-18:]:
        timing = f" dialog={delta - dialog:+.2f}s" if dialog is not None else ""
        print(f"  {delta:+7.2f}s process={proc} operation={op} markers={tags} site={site}{timing}")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("trace_directory", type=Path)
    modes = parser.add_mutually_exclusive_group()
    modes.add_argument("--identity-history", action="store_true", help="compare early and recent Identity Manager events")
    modes.add_argument("--sdk-trace", action="store_true", help="show recent events from SDK logs updated since launch")
    args = parser.parse_args()
    run = args.trace_directory.resolve(strict=True)
    marker = datetime.fromisoformat((run / "marker-time.txt").read_text().strip())
    if marker.tzinfo is None:
        parser.error("trace marker requires a time-zone offset")
    drive = run.parent / "candidate-prefix/drive_c"
    if not drive.is_dir():
        parser.error("candidate-prefix/drive_c was not found beside the trace directory")
    log = acad_log(run, marker)
    if (args.identity_history or args.sdk_trace) and (log is None or log[1] > marker):
        parser.error("the AutoCAD launch time could not be read from the trace directory")
    dialog = dialog_offset(log, marker)
    if dialog is None:
        print("dialog_before_enter=unavailable")
    else:
        print(f"dialog_before_enter={-dialog:+.2f}s clock=boottime_estimate")
    groups = {
        "identity": ("users/*/AppData/Local/Autodesk/Identity Services/Log/IdServices*.log",),
        "sdk": ("users/*/AppData/Local/Autodesk/Logs/AdlSdk*.log", "ProgramData/Autodesk/Adlm/AdlSdk*.log"),
        "service": ("ProgramData/Autodesk/AdskLicensingService/Log/AdskLicensingService*.log",),
    }
    start, end = -90, 8
    if args.identity_history:
        groups = {"identity": groups["identity"]}
        start, end = (log[1] - marker).total_seconds(), dialog if dialog is not None else 0
    elif args.sdk_trace:
        groups = {"sdk": groups["sdk"]}
        start = (log[1] - marker).total_seconds()
        end = dialog if dialog is not None else 0
    for kind, patterns in groups.items():
        paths = sorted({p.resolve() for pattern in patterns for p in drive.glob(pattern) if p.is_file()})
        if args.sdk_trace:
            paths = [path for path in paths if path.stat().st_mtime >= log[1].timestamp()]
        summarize(kind, paths, marker, dialog, start=start, end=end,
                  identity_history=args.identity_history, sdk_activity=args.sdk_trace)


if __name__ == "__main__":
    main()
