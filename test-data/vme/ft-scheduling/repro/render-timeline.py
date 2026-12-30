"""Recreate the checked-in standalone HTML from frozen timeline data."""

import argparse
import gzip
from pathlib import Path

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("output", type=Path)
args = parser.parse_args()
here = Path(__file__).resolve().parent
template = (here / "timeline-template.html").read_text()
with gzip.open(here / "timeline-data.json.gz", "rt", encoding="utf-8") as source:
    data = source.read()
assert template.count("__DATA__") == 1
args.output.write_text(template.replace("__DATA__", data))
