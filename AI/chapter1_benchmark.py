#!/usr/bin/env python3
"""Portable offline basin AI benchmark. Run using the project's virtual environment."""
import argparse, json, pathlib, platform, re, subprocess, sys, time

def main():
    ap=argparse.ArgumentParser();ap.add_argument('--device',default='CPU');ap.add_argument('--root',type=pathlib.Path,default=pathlib.Path(__file__).resolve().parents[1]);args=ap.parse_args()
    root=args.root.resolve(); docs=root/'DOCUMENTATION';docs.mkdir(exist_ok=True)
    machine=re.sub(r'[^A-Za-z0-9_-]','_',platform.node()) or 'machine'
    output=docs/f'ai_benchmark_{machine}.json'
    tool=root/'GAME'/'tools'/'chapter_basin_ai.py'
    start=time.perf_counter()
    result=subprocess.run([sys.executable,str(tool),'--output',str(output),'--device',args.device],capture_output=True,text=True,timeout=180)
    if result.returncode or not output.exists():
        raise RuntimeError(result.stderr or 'Benchmark output missing')
    data=json.loads(output.read_text(encoding='utf8'));data.update(machine=platform.node(),platform=platform.platform(),processor=platform.processor(),python=platform.python_version(),total_process_seconds=time.perf_counter()-start)
    output.write_text(json.dumps(data,indent=2),encoding='utf8');print(output);print(json.dumps(data,indent=2))
    return 0 if data.get('status')=='openvino' else 2
if __name__=='__main__':raise SystemExit(main())
