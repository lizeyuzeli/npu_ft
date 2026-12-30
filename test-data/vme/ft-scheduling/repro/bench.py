import csv
import json
import os
from pathlib import Path

import cocotb
import numpy as np
from cocotb.triggers import FallingEdge, ReadOnly
from cocotb.utils import get_sim_time
from coralnpu_test_utils.coralflow.runner import coralflow_test



async def watch(dut, name):
    rob = dut.core.score.retirement_buffer
    pe = dut.core.rvvCore.rvvCoreWrapper.core.backend.vme.zvtPeArray
    head_valid = dut.core.score["_fetch_io_inst_lanes_0_valid"]
    head_pc = dut.core.score["_fetch_io_inst_lanes_0_bits_addr"]
    lsu_capacity = dut.core.score["_lsu_io_queueCapacity"]
    rob_lanes = [tuple(rob[f"io_inst_{i}_{field}"] for field in ("valid", "ready", "bits_addr"))
                 for i in range(4)]
    with Path(f"enq-{name}.csv").open("w", newline="") as fd:
        writer = csv.writer(fd)
        writer.writerow(["time_ps", "nspace", "g0", "nretired", "lane0", "lane1", "lane2", "lane3", "front_pc", "lsu_capacity"])
        while True:
            await FallingEdge(dut.io_aclk)
            await ReadOnly()
            fired = [str(int(addr.value)) if str(valid.value) == str(ready.value) == "1" else ""
                     for valid, ready, addr in rob_lanes]
            g0 = str(pe.cntEn.value) == "1" and str(pe.cnt.value) == "00" and (not hasattr(pe, "pass") or str(pe["pass"].value) == "0")
            writer.writerow([int(get_sim_time(unit="ps")), str(rob.io_nSpace.value), int(g0),
                             str(rob.io_nRetired.value), *fired, int(head_pc.value) if str(head_valid.value) == "1" else "",
                             str(lsu_capacity.value)])

@coralflow_test
async def scheduled_credit_grid(fixture):
    elf_dir = Path(os.environ["VME_ELF_DIR"])
    rng = np.random.default_rng(42)
    a = rng.integers(-128, 128, (32, 32), dtype=np.int8)
    b = rng.integers(-128, 128, (32, 32), dtype=np.int8)
    a[0, 0] = b[0, 0] = -128
    expected = a.astype(np.int32) @ b.astype(np.int32)
    packed = a.reshape(2, 16, 32).transpose(0, 2, 1).copy()
    dut = fixture.core_mini_axi.dut
    retire = dut.core.score.retirement_buffer
    vme = dut.core.rvvCore.rvvCoreWrapper.core.backend.vme
    results = []
    plan = os.environ.get("REORDER_GRID", "").split()
    grid = [(name, int(limit)) for name, limit in (item.split(":") for item in plan)]
    assert grid and all(16 <= limit <= 32 for _, limit in grid)
    for name, limit in grid:
        elf = elf_dir / (name + ".elf")
        start = int(get_sim_time(unit="ps"))
        await fixture.load_elf_and_lookup_symbols(
            str(elf), ["input", "weights", "output", "elapsed", "tile_packed"], optional=False,
        )
        retire.exp_credit_limit.value = limit
        speed = getattr(vme, "exp_retire_speed", None)
        if speed is not None:
            speed.value = 0
        await fixture.write("input", a)
        await fixture.write("weights", b)
        await fixture.write("output", np.bitwise_not(expected))
        await fixture.write("tile_packed", np.bitwise_not(packed))
        trace = cocotb.start_soon(watch(dut, f"{name}-{limit}"))
        try:
            core_cycles = await fixture.run_to_halt(timeout_cycles=3300)
        finally:
            trace.cancel()
        end = int(get_sim_time(unit="ps"))
        out = np.asarray(await fixture.read("output", expected.nbytes), dtype=np.uint8)
        packed_a = np.asarray(await fixture.read("tile_packed", packed.size), dtype=np.uint8)
        np.testing.assert_array_equal(out.view("<i4").reshape(expected.shape), expected)
        np.testing.assert_array_equal(packed_a.view("i1").reshape(packed.shape), packed)
        results.append(dict(name=name, limit=limit, begin_ps=start, end_ps=end, core_cycles=core_cycles,
                            cycles=await fixture.read_word("elapsed")))
        Path("results.json").write_text(json.dumps(results, indent=2) + "\n")
