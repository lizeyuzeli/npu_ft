"""Run the archived credit-limit workload on a matching VCS model."""

import argparse
import os
from pathlib import Path
from xml.etree import ElementTree


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("model", type=Path, help="compiled VCS model directory")
    parser.add_argument("elf_dir", type=Path, help="output of build-kernels.sh")
    parser.add_argument("output", type=Path, help="independent directory for waves and CSVs")
    parser.add_argument("grid", nargs="+", help="kernel:credits, e.g. a3-b2:26")
    args = parser.parse_args()
    from cocotb_tools.runner import get_runner

    output = args.output.resolve()
    output.mkdir(parents=True, exist_ok=True)
    os.environ.setdefault("OPENBLAS_NUM_THREADS", "1")
    os.environ["PYTHONDONTWRITEBYTECODE"] = "1"
    os.environ.update(CORALFLOW_TARGET="vcs", CORALFLOW_SUITE="vme_test", CORALFLOW_HIGHMEM="0")
    os.environ["REORDER_GRID"] = " ".join(args.grid)
    os.environ["VME_ELF_DIR"] = str(args.elf_dir.resolve())
    result = get_runner("vcs").test(
        hdl_toplevel="VmeCoreMiniAxi",
        hdl_toplevel_lang="verilog",
        test_module="bench",
        testcase="scheduled_credit_grid",
        seed=42,
        build_dir=args.model.resolve(),
        test_dir=output,
        test_args=["+fsdb+struct", "+fsdb+mda", "+VME_FT_TRACE=ft.log"],
        waves=True,
        results_xml="results.xml",
    )
    cases = ElementTree.parse(result).findall(".//testcase")
    if len(cases) != 1 or any(cases[0].find(tag) is not None
                              for tag in ("failure", "error", "skipped")):
        raise SystemExit(f"Simulation did not pass: {result}")


if __name__ == "__main__":
    main()
