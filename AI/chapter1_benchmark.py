#!/usr/bin/env python3
"""Run the current Chapter 1 basin benchmark on an actual Intel Windows PC."""
import argparse
import json
import pathlib
import platform
import re
import subprocess
import sys
import tempfile
import time


def intel_cpu_name():
    if platform.system() != "Windows":
        raise RuntimeError("Intel competition validation requires Windows.")
    import openvino as ov
    core = ov.Core()
    name = str(core.get_property("CPU", "FULL_DEVICE_NAME")).strip()
    if not name or "intel" not in name.casefold():
        raise RuntimeError(f"Intel CPU required for this validation; detected {name!r}.")
    return name


def main():
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--device", default="CPU")
    ap.add_argument("--root", type=pathlib.Path,
                    default=pathlib.Path(__file__).resolve().parents[1])
    args = ap.parse_args()
    cpu = intel_cpu_name()
    root = args.root.resolve()
    tool = root / "GAME_Chapter1_Story" / "tools" / "chapter_basin_ai.py"
    if not tool.is_file():
        raise RuntimeError(f"Current Chapter 1 benchmark tool missing: {tool}")
    docs = root / "DOCUMENTATION"
    docs.mkdir(exist_ok=True)
    machine = re.sub(r"[^A-Za-z0-9_-]", "_", platform.node()) or "machine"
    output = docs / f"ai_benchmark_{machine}.json"
    start = time.perf_counter()
    # A temporary result prevents old measurements from being mistaken for a new run.
    with tempfile.TemporaryDirectory(prefix="namma-intel-benchmark-") as directory:
        fresh = pathlib.Path(directory) / "result.json"
        result = subprocess.run(
            [sys.executable, str(tool), "--output", str(fresh), "--device", args.device],
            capture_output=True, text=True, timeout=180)
        if result.returncode or not fresh.is_file():
            raise RuntimeError(result.stderr or "New benchmark output missing")
        data = json.loads(fresh.read_text(encoding="utf8"))
    if data.get("status") != "openvino":
        print(json.dumps(data, indent=2), file=sys.stderr)
        return 2
    if args.device == "CPU" and data.get("device") != "CPU":
        raise RuntimeError(f"Unexpected execution device: {data.get('device')}")
    data.update(machine=platform.node(), platform=platform.platform(),
                processor=cpu, python=platform.python_version(),
                total_process_seconds=time.perf_counter()-start,
                validation_scope="Current Intel Windows benchmark only")
    # Replace the machine's report only after a fresh successful measurement.
    temporary = output.with_suffix(".tmp")
    temporary.write_text(json.dumps(data, indent=2), encoding="utf8")
    temporary.replace(output)
    print(output)
    print(json.dumps(data, indent=2))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
