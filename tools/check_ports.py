"""G4 và G5 kiểm tra quy ước mã nguồn. Chạy từ gốc repo."""
import re
import shutil
import sys
from pathlib import Path

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
import port_lint


files = port_lint.sources()
sources = {str(path.relative_to(port_lint.ROOT)): port_lint.code(path.read_text()) for path in files}
tests = "\n".join(src for name, src in sources.items() if name.startswith(("Example/Tests/", "Example/submodules/Tests/", "Examples/SwiftPMSmoke/")))
ports = {match[1] for src in sources.values() for match in port_lint.PORT.finditer(src)}

expected = {(module, name) for module, names in {
    "Authentication": ("authentication", "login", "logout", "currentUser"),
    "Dashboard": ("dashboard",),
    "EmployeeManagement": ("employeeManagement",),
    "EmployeeManagementPlugins": ("employeeList",),
}.items() for name in names}
declared = {(port_lint.target(Path(path)), name) for path, src in sources.items()
            for _, name, _ in port_lint.declarations(src)}
missing = [f"{module}.{name}" for module, name in sorted(expected - declared)]
missing += [p for p in sorted(ports) if not re.search(r"\.io\(\s*\." + p + r"\s*\)", tests)]
if missing:
    print("FAIL [G4] Thiếu test .io cho", ", ".join(missing))
else:
    print(f"PASS [G4] Đã kiểm tra {len(ports)} tên port")

# Trên runner, HEAD trùng với checkout. Kiểm tra cả mã đã commit và thay đổi cục bộ.
cast_pattern = re.compile(r"\bas[?!]\s+\w+(?:Input|Output)\b")
casts = [
    f"{name}:{number}: {line.strip()}"
    for name, source in sources.items()
    for number, line in enumerate(source.splitlines(), start=1)
    if cast_pattern.search(line)
]
if casts:
    print("FAIL [G5] Ép kiểu Input/Output", *casts, sep="\n")
else:
    print("PASS [G5] Không thấy cast Input/Output trong mã nguồn")
errors = list(port_lint.unsafe_declarations(files))
for error in errors:
    print(error)
warnings = []
if shutil.which("swiftlint"):
    warnings = port_lint.lint(files)
    port_lint.report(warnings)
    print(f"{'WARN' if warnings else 'PASS'} [G5] SwiftLint BoardPort — {len(warnings)} cảnh báo")
else:
    print("WARN [G5] Thiếu SwiftLint, chưa kiểm tra các đường gọi bỏ qua port")
sys.exit(int(bool(missing or casts or errors or warnings)))
