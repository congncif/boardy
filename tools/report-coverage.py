"""Báo cáo coverage của hai suite SwiftPM theo từng target."""
import json
from pathlib import Path
import subprocess
import sys


def report(log, targets):
    results = [line.strip() for line in log.read_text().splitlines() if line.strip().endswith(".xcresult")]
    if not results:
        raise SystemExit(f"Không tìm thấy .xcresult trong {log}")
    raw = subprocess.check_output(["xcrun", "xccov", "view", "--report", "--json", results[-1]])
    log.with_suffix(".coverage.json").write_bytes(raw)
    missing = set(targets)
    for target in json.loads(raw)["targets"]:
        name = target["name"]
        if name.removesuffix(".o") in targets:
            if not target["executableLines"]:
                raise SystemExit(f"Không có dòng thực thi cho {name} trong {log}")
            missing.discard(name.removesuffix(".o"))
            print(f"{name}: {target['coveredLines']}/{target['executableLines']} dòng ({target['lineCoverage']:.2%})")
            if name.removesuffix(".o") == "Boardy":
                core = [file for file in target["files"] if "/Boardy/Core/" in file["path"]]
                covered = sum(file["coveredLines"] for file in core)
                total = sum(file["executableLines"] for file in core)
                if not total:
                    raise SystemExit(f"Thiếu coverage của Boardy/Core trong {log}")
                print(f"  Boardy/Core: {covered}/{total} dòng ({covered / total:.2%})")
    if missing:
        raise SystemExit(f"Thiếu coverage trong {log} cho {', '.join(sorted(missing))}")


if __name__ == "__main__":
    directory = Path(sys.argv[1])
    report(directory / "G2-package.log", {"Boardy", "BoardyLegacy"})
    report(directory / "G2-example.log", {"BoardyExample.app", "BoardyExampleFeatures"})
