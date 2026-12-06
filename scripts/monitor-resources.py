#!/usr/bin/env python3
"""Lightweight runner-wide counters sampled during make, no added build dependencies."""
import csv
import os
import signal
import sys
import time
from datetime import datetime, timezone
from pathlib import Path

out = Path(sys.argv[1])
interval = 10
stop = False
def terminate(*_):
    global stop
    stop = True

signal.signal(signal.SIGTERM, terminate)
signal.signal(signal.SIGINT, terminate)
page_mib = os.sysconf("SC_PAGE_SIZE") / 1048576

def countfile(path):
    return {k.rstrip(":"): int(v[0]) for k, *v in
            (s.split() for s in Path(path).read_text().splitlines()) if v}

def pressure(kind):
    try:
        lines = Path("/proc/pressure/"+kind).read_text().splitlines()
    except OSError:
        return {}
    return {p[0]: int(next(x.split("=")[1] for x in p[1:] if x.startswith("total=")))
            for p in (l.split() for l in lines)}

def snapshot():
    s = dict(t=time.monotonic(), mem=countfile("/proc/meminfo"),
             vm=countfile("/proc/vmstat"),
             cpu=list(map(int, Path("/proc/stat").read_text().splitlines()[0].split()[1:9])),
             pressure={k: pressure(k) for k in ("cpu","memory","io")}, disk={})
    try:
        lines = Path("/proc/diskstats").read_text().splitlines()
    except OSError:
        lines = []
    for line in lines:
        a = line.split()
        dev = a[2]
        if len(a) < 14 or not Path("/sys/block",dev).exists() or dev.startswith(("loop","ram","zram","dm-","md","sr")):
            continue
        # Linux /proc/diskstats sectors are always 512 bytes, not native block size.
        s["disk"][dev] = list(map(int, a[3:14]))
    return s

def delta(a,b,i):
    return max(0,b[i]-a[i])

with (out/"resource-memory-cpu.csv").open("w", newline="", buffering=1) as f, \
     (out/"resource-disk.csv").open("w", newline="", buffering=1) as g:
    w,dw = csv.writer(f),csv.writer(g)
    w.writerow(["utc","elapsed_s","mem_used_est_MiB","mem_available_MiB","swap_used_MiB",
                "cpu_busy_pct","cpu_iowait_pct","swap_in_MiB_s","swap_out_MiB_s",
                "major_faults_s","cpu_some_pct","mem_some_pct","mem_full_pct",
                "io_some_pct","io_full_pct"])
    dw.writerow(["utc","elapsed_s","device","read_MiB_s","write_MiB_s","read_IOPS",
                 "write_IOPS","rw_await_ms","io_busy_pct"])
    a = snapshot()
    start = a["t"]
    while True:
        # Wake promptly on signal; always collect final sample.
        for _ in range(interval*2):
            if stop:
                break
            time.sleep(.5)
        b = snapshot()
        dt = b["t"]-a["t"]
        if dt >= .25:
            stamp = datetime.now(timezone.utc).isoformat(timespec="seconds")
            elapsed = round(b["t"]-start,2)
            m,vm = b["mem"],b["vm"]
            cpu = [delta(a["cpu"],b["cpu"],i) for i in range(8)]
            total = sum(cpu) or 1
            def rate(k): return max(0, vm.get(k,0)-a["vm"].get(k,0))/dt
            def psi(k,p):
                if p not in b["pressure"][k] or p not in a["pressure"][k]:
                    return None
                return max(0,b["pressure"][k][p]-a["pressure"][k][p])/(dt*10000)
            vals = [(m["MemTotal"]-m["MemAvailable"])/1024,m["MemAvailable"]/1024,
                    (m["SwapTotal"]-m["SwapFree"])/1024,
                    100*(total-cpu[3]-cpu[4])/total,100*cpu[4]/total,
                    rate("pswpin")*page_mib,rate("pswpout")*page_mib,rate("pgmajfault"),
                    psi("cpu","some"),psi("memory","some"),psi("memory","full"),
                    psi("io","some"),psi("io","full")]
            w.writerow([stamp,elapsed]+[round(v,3) if v is not None else "" for v in vals])
            for dev in sorted(a["disk"].keys() & b["disk"].keys()):
                x,y = a["disk"][dev],b["disk"][dev]
                rd,wr = delta(x,y,0),delta(x,y,4)
                vals = [delta(x,y,2)/2048/dt,delta(x,y,6)/2048/dt,rd/dt,wr/dt,
                        (delta(x,y,3)+delta(x,y,7))/(rd+wr) if rd+wr else 0,
                        delta(x,y,9)/(dt*10)]
                dw.writerow([stamp,elapsed,dev]+[round(v,3) if v is not None else "" for v in vals])
        a = b
        if stop:
            break
