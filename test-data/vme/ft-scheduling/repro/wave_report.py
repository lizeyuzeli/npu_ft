"""Export falling-edge VME events from the archived model's FSDB hierarchy."""

import argparse
import csv
from pathlib import Path
import subprocess
import tempfile

BACKEND = "/VmeCoreMiniAxi/core/rvvCore/rvvCoreWrapper/core/backend"
VME = BACKEND + "/vme"
SCORE = "/VmeCoreMiniAxi/core/score"
SIGNALS = {
    "clk": VME + "/clk",
    "nspace": SCORE + "/retirement_buffer/io_nSpace",
    "rs_count": BACKEND + "/u_zvt_rs/entry_count",
    "pe_accept": VME + "/zvtPeArray/cntEn",
    "pe_group": VME + "/zvtPeArray/cnt",
    "uop_valid": VME + "/uopVld",
    "uop_ready": VME + "/uopRdy",
    "rt_valid": VME + "/vmeRtVld",
    "rt_ready": VME + "/vmeRtRdy",
    "rt_pc": VME + "/vmeRtCmdD1.inst_pc",
    "lane0_lsu_valid": SCORE + "/_dispatch_io_lsu_0_valid",
    "lane0_lsu_pc": SCORE + "/_dispatch_io_lsu_0_bits_pc",
    "map_push": BACKEND + "/mapinfo_valid_dp2lsu",
    "map_pop": BACKEND + "/pop_mapinfo",
    "map_head_pc": BACKEND + "/mapinfo[0].uop_pc",
    "lsu_valid": BACKEND + "/uop_lsu_valid_lsu2rvv",
    "lsu_ready": BACKEND + "/uop_lsu_ready_rvv2lsu",
    "lsu_vd": BACKEND + "/uop_lsu_lsu2rvv[0].vregfile_write_addr",
}
FT_SIGNALS = {
    "pe_pass": VME + "/zvtPeArray/pass",
    "ft_check_pass": VME + "/ft_pass",
    "ft_checked_pc": VME + "/ft_pass_pc",
}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("fsdb", type=Path)
    parser.add_argument("output", type=Path)
    parser.add_argument("--origin-ps", type=int, required=True)
    parser.add_argument("--first-cycle", type=int, required=True)
    parser.add_argument("--last-cycle", type=int, required=True)
    parser.add_argument("--ft-on", action="store_true")
    args = parser.parse_args()
    signals = {**SIGNALS, **FT_SIGNALS} if args.ft_on else SIGNALS
    period = 1250
    begin = args.origin_ps + period * args.first_cycle
    end = args.origin_ps + period * args.last_cycle
    with tempfile.TemporaryDirectory() as work:
        raw = Path(work) / "raw.csv"
        command = ["fsdbreport", str(args.fsdb.resolve()), "-bt", f"{begin-1}ps",
                   "-et", f"{end}ps", "-s"]
        for alias, path in signals.items():
            command.extend((path, "-a", alias))
        result = subprocess.run([*command, "-csv", "-o", str(raw), "-nolog"],
                                cwd=work, capture_output=True, text=True, check=True)
        if not raw.is_file() or not raw.stat().st_size:
            raise SystemExit(result.stdout + result.stderr)
        fields = [key for key in signals if key != "clk"]
        with raw.open() as src, args.output.open("w", newline="") as dst:
            writer = csv.DictWriter(dst, fieldnames=["cycle", "time_ps", *fields])
            writer.writeheader()
            prev = None
            count = 0
            for row in csv.DictReader(src):
                falling = prev == "1" and row["clk"] == "0"
                prev = row["clk"]
                if not falling:
                    continue
                time_ps = int(row["Time(1ps)"])
                t, fraction = divmod(time_ps - args.origin_ps, period)
                if not fraction and args.first_cycle <= t <= args.last_cycle:
                    writer.writerow({"cycle": t, "time_ps": time_ps,
                                     **{key: row[key] for key in fields}})
                    count += 1
            assert count == args.last_cycle - args.first_cycle + 1, count


if __name__ == "__main__":
    main()
