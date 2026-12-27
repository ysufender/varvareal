#!/usr/bin/env python3
"""Test all 256 Uxn opcodes against uxncli.

    python3 tests/isa/run.py              everything
    python3 tests/isa/run.py ADD JMP2r    by base name or exact opcode
    python3 tests/isa/run.py -j 8         use 8 simulator processes
"""
import argparse, os, pathlib, subprocess, sys
from concurrent.futures import ThreadPoolExecutor

HERE = pathlib.Path("tests/isa")
OUT = pathlib.Path("build/isa")
UXNCLI = "thirdparty/uxncli/bin/uxncli"
DRIFBLIM = "thirdparty/drifblim.rom"

NAMES = ("LIT INC POP NIP SWP ROT DUP OVR EQU NEQ GTH LTH JMP JCN JSR STH "
         "LDZ STZ LDR STR LDA STA DEI DEO ADD SUB MUL DIV AND ORA EOR SFT").split()
MODES = ["", "2", "r", "2r", "k", "2k", "kr", "2kr"]
PAIRS = [(0x85f0, 0x1234), (0x0505, 0x0505), (0x0103, 0x0000)]   # carry, equal, zero

def cases():
    """Yield (opcode, uxntal, number of 00 fetches to run past)."""
    yield "BRK", "#11 BRK #22", 1
    for cond in ("00", "01"):
        yield "JCI", f"#{cond} ?t #11 @t #22", 0
    yield "JMI", "!t #11 @t #22", 0
    yield "JSI", "sub #22 BRK @sub #11", 0
    for name, short, lit in (("LIT", 0, "LIT 12"), ("LIT2", 1, "LIT2 1234"),
                             ("LITr", 0, "LITr 12"), ("LIT2r", 1, "LIT2r 1234")):
        yield name, f"#aa LITr bb {lit} #cc", 0

    for base in NAMES[1:]:
        for mode in MODES:
            op, wide, ret = base + mode, "2" in mode, "r" in mode
            r = "r" if ret else ""

            def x(v):      # a value as wide as the instruction
                return f"LIT2{r} {v:04x}" if wide else f"LIT{r} {v & 0xff:02x}"

            def b(v):      # always one byte
                return f"LIT{r} {v:02x}"

            def run(*inputs, after="", data=""):
                # aa and bb are guards under both stacks
                return op, " ".join(["#aa LITr bb", *inputs, op, after, data]), 0

            cell = "BRK |0140 @cell c1 c2 c3 c4"
            if base in ("INC", "POP", "DUP", "STH"):
                for v in (0x12ff, 0x0034):
                    yield run(x(v))
            elif base in ("NIP", "SWP", "OVR"):
                yield run(x(0x1234), x(0x5678))
            elif base == "ROT":
                yield run(x(0x1234), x(0x5678), x(0x9abc))
            elif base in ("EQU", "NEQ", "GTH", "LTH", "ADD", "SUB", "MUL", "DIV",
                          "AND", "ORA", "EOR"):
                for a, c in PAIRS:
                    yield run(x(a), x(c))
            elif base == "SFT":
                for s in (0x00, 0x04, 0x30, 0x31):
                    yield run(x(0x8ff5), b(s))
            elif base in ("JMP", "JCN", "JSR"):
                target = f"LIT2{r} =t" if wide else f"LIT{r} _t"
                conds = ([b(0)], [b(1)]) if base == "JCN" else ([],)
                for cond in conds:
                    yield run(*cond, target, after="#11 BRK @t #22")
            elif base == "LDZ":
                yield run(b(0x04))
            elif base == "STZ":
                yield run(x(0x1234), b(0x04))
            elif base == "LDR":
                yield run(f"LIT{r} _cell", data=cell)
            elif base == "STR":
                yield run(x(0x1234), f"LIT{r} _cell", data=cell)
            elif base == "LDA":
                yield run(f"LIT2{r} 0204")
            elif base == "STA":
                yield run(x(0x1234), f"LIT2{r} 0204")
            elif base == "DEI":    # 30..31 are unused device ports on uxncli
                yield op, f"#5a6b #30 DEO2 #aa LITr bb {b(0x30)} {op}", 0
            elif base == "DEO":
                yield op, f"#aa LITr bb {x(0x1234)} {b(0x30)} {op} #30 DEI2", 0

def sh(*cmd, **kw):
    return subprocess.run(cmd, text=True, capture_output=True, **kw)

def must(*cmd):
    r = sh(*cmd)
    if r.returncode:
        sys.exit(f"$ {' '.join(cmd)}\n{r.stdout}{r.stderr}")

def build():
    OUT.mkdir(parents=True, exist_ok=True)
    src = pathlib.Path("thirdparty/uxncli/src/uxncli.c").read_text()
    (OUT / "uxn_dump.c").write_text(src + (HERE / "uxn_dump.c").read_text())
    must("cc", "-O2", "-o", str(OUT / "uxn-dump"), str(OUT / "uxn_dump.c"))

    # tests/isa/sim_ram.vhdl is analyzed last so it replaces ram_ext_opt's architecture
    ghdl = ["--std=08", f"--workdir={OUT}"]
    files = [str(p) for p in pathlib.Path(".").glob("*.vhdl")]
    must("ghdl", "-i", *ghdl, *files, str(HERE / "isa_tb.vhdl"))
    must("ghdl", "-m", *ghdl, "isa_tb")
    must("ghdl", "-a", *ghdl, str(HERE / "sim_ram.vhdl"))
    must("ghdl", "-m", *ghdl, "isa_tb")

def assemble(i, source):
    tal, rom = OUT / f"{i}.tal", OUT / f"{i}.rom"
    rom.unlink(missing_ok=True)
    tal.write_text(f"|100 {source}\n")
    r = sh(UXNCLI, DRIFBLIM, str(tal), str(rom))
    if not rom.exists():
        sys.exit(f"could not assemble {source!r}:\n{r.stderr}")
    return rom

def reference(rom):
    r = sh(str(OUT / "uxn-dump"), str(rom), timeout=10)
    return r.stderr.split("STATE ;")[1].split()

def image(rom):
    mem = bytearray(1024)
    for i in range(16):
        mem[i], mem[0x200 + i] = 0xa0 + i, 0xb0 + i
    data = rom.read_bytes()
    mem[0x100:0x100 + len(data)] = data
    return mem.hex()

def simulate(n, lines):
    path = OUT / f"cases_{n}"
    path.write_text("".join(lines))
    r = sh("ghdl", "-r", "--std=08", f"--workdir={OUT}", "isa_tb", f"-gCASES={path}")
    states = {}
    for line in r.stdout.splitlines():
        if line.startswith("R "):
            _, i, status, _, *state = line.split()
            states[int(i)] = (status, [s.lower() for s in state])
    return states, r.stdout[-2000:] + r.stderr[-2000:]

def show(state):
    w, r, mem = " ".join(state).split(";")[:3]
    return f"wst[{w.strip()}] rst[{r.strip()}]", mem.split()

def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("only", nargs="*")
    ap.add_argument("-j", type=int, default=os.cpu_count())
    args = ap.parse_args()

    base = lambda op: op.rstrip("2kr") if op[:3] in NAMES else op
    todo = [c for c in cases()
            if not args.only or c[0] in args.only or base(c[0]) in args.only]
    if not todo:
        sys.exit("no matching opcodes")
    build()

    want, lines = [], []
    for i, (op, source, skip) in enumerate(todo):
        rom = assemble(i, source)
        want.append(reference(rom))
        lines.append(f"{i} {skip} {image(rom)}\n")

    jobs = max(1, min(args.j, len(lines)))
    got, logs = {}, []
    with ThreadPoolExecutor(jobs) as pool:
        for states, log in pool.map(simulate, range(jobs), [lines[n::jobs] for n in range(jobs)]):
            got.update(states)
            logs.append(log)

    result, report = {}, []
    for i, (op, source, skip) in enumerate(todo):
        status, state = got.get(i, ("no output", None))
        # BRK must halt the CPU, so its case is expected to run out of cycles
        ok = state == want[i] and status == ("timeout" if skip else "stop")
        result[op] = result.get(op, True) and ok
        if not ok:
            report.append(f"\n{op}: {source}\n  cpu {status}")
            if state:
                (ws, wm), (cs, cm) = show(want[i]), show(state)
                report.append(f"  uxncli {ws}\n  cpu    {cs}")
                if wm != cm:
                    report.append("  memory differs")

    (OUT / "failures.txt").write_text("\n".join(report) + "\n")
    print(f"{'':6}" + "".join(f"{m or '-':>6}" for m in MODES))
    for name in NAMES[1:]:
        if any(name + m in result for m in MODES):
            print(f"{name:6}" + "".join(
                f"{ {True: 'ok', False: 'FAIL', None: '.'}[result.get(name + m)]:>6}" for m in MODES))
    for op in ("BRK", "JCI", "JMI", "JSI", "LIT", "LIT2", "LITr", "LIT2r"):
        if op in result:
            print(f"{op:6}{'ok' if result[op] else 'FAIL':>6}")
    passed = sum(result.values())
    print(f"\n{passed}/{len(result)} opcodes pass, {len(todo)} cases. Details: {OUT}/failures.txt")
    if len(got) != len(todo):
        print("The simulator did not finish every case:\n" + "\n".join(logs))
    sys.exit(passed != len(result))

if __name__ == "__main__":
    main()
