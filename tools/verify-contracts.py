"""Kiểm tra lỗi kết thúc tiến trình bằng sản phẩm Debug SwiftPM của Boardy."""
import json
import os
from pathlib import Path
import platform
import signal
import subprocess
import sys
import tempfile

products = Path(sys.argv[1]).resolve()
minimum = sys.argv[2]
device_name = sys.argv[3]
simctl = ["xcrun", "simctl"]
devices = json.loads(subprocess.check_output(simctl + ["list", "devices", "available", "-j"]))["devices"]
matches = [(tuple(map(int, runtime.split("iOS-")[1].split("-"))), device)
           for runtime, group in devices.items() if "iOS-" in runtime
           for device in group if device["name"] == device_name]
if not matches:
    raise SystemExit(f"Thiếu simulator {device_name}")
_, device = max(matches, key=lambda match: match[0])
udid = device["udid"]
cases = {
    "erased": ("BoardPort.swift", "BoardPort yêu cầu kiểu cụ thể"),
    "factory": ("BoardPort.swift", "factory phải dùng nguyên identifier"),
    "reboundID": ("BoardPort.swift", "Không thể đổi hợp đồng BoardID"),
    "wildcardID": ("BoardPort.swift", "ID trống hoặc dành cho barrier"),
    "gatewayID": ("BoardPort.swift", "ID trống hoặc dành cho barrier"),
    "barrierID": ("BoardPort.swift", "ID trống hoặc dành cho barrier"),
    "context": ("InstallableBoard.swift", "CONTEXT NOT FOUND", "Could not access `rootViewController`"),
    "releasedContext": ("InstallableBoard.swift", "Could not access `rootViewController`"),
    "rootlessWindow": ("InstallableBoard.swift", "Could not access `rootViewController`"),
    "detachedView": ("InstallableBoard.swift", "Could not access `window`"),
    "missingNavigation": ("InstallableBoard.swift", "Could not access `navigationController`"),
    "missingTabBar": ("InstallableBoard.swift", "Could not access `tabBarController`"),
    "serviceMap": ("ServiceMap.swift", "was not installed into any motherboard"),
    "input": ("DedicatedBoard.swift", "Cannot convert input"),
    "legacyCommand": ("InteractableBoard.swift", "Received command", "expected type is Int"),
    "flow": ("BoardFlow.swift", "Flow with mismatch data type"),
    "guaranteedFlow": ("BoardActivateFlow.swift", "Flow with mismatch data type"),
}
with tempfile.TemporaryDirectory() as tmp:
    executable = Path(tmp) / "ContractProbe"
    target = f"{platform.machine()}-apple-ios{minimum}-simulator"
    subprocess.run(["xcrun", "--sdk", "iphonesimulator", "swiftc", "-Xfrontend", "-verify", "-target", target,
                    "-I", products, Path(__file__).resolve().parents[1] / "Example/Tests/ContractFailures/ContractProbe.swift",
                    products / "Boardy.o", products / "BoardyLegacy.o", products / "UIComposable.o",
                    "-profile-generate", "-o", executable], check=True)
    subprocess.run(simctl + ["bootstatus", udid, "-b"], check=True, timeout=240)
    try:
        for name in ["control", *cases]:
            # Lần nạp UIKit đầu tiên trên máy CI có thể chậm dù bootstatus đã hoàn tất.
            # Dùng file để việc chờ simctl không phụ thuộc EOF của pipe kế thừa.
            timeout = 180 if name == "control" else 60
            log = Path(tmp) / f"{name}.log"
            with log.open("wb") as stream:
                try:
                    result = subprocess.run(simctl + ["spawn", udid, executable, name],
                                            stdout=stream, stderr=subprocess.STDOUT, timeout=timeout,
                                            env=dict(os.environ, SIMCTL_CHILD_LLVM_PROFILE_FILE="/dev/null"))
                except subprocess.TimeoutExpired:
                    raise SystemExit(f"FAIL {name} (timeout {timeout}s)\n{log.read_text(errors='replace')}")
            output = log.read_text(errors="replace")
            if name == "control":
                passed = result.returncode == 0 and "control passed" in output
            else:
                passed = result.returncode in (128 + signal.SIGTRAP, 128 + signal.SIGILL) and all(
                    fragment in output for fragment in cases[name])
            if not passed:
                raise SystemExit(f"FAIL {name} (exit {result.returncode})\n{output}")
            print("PASS", name, flush=True)
    finally:
        if device["state"] == "Shutdown":
            subprocess.run(simctl + ["shutdown", udid], check=True)
