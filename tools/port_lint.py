"""Sinh SwiftLint custom rule từ khai báo BoardPort trong từng module Boardy."""
import json
import re
import subprocess
import tempfile
from collections import defaultdict
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SWIFT = ("*.swift", ":(exclude)tools/templates/**")
PORT = re.compile(r"\bstatic\s+(?:let|var)\s+(\w+)\s*:\s*(?:Simple)?BoardPort\s*<")
INIT = re.compile(r"[^{};]+>\s*(?:\{|=)\s*(?:return\s+)?(?:\.init|(?:Simple)?BoardPort(?:<[^{};]+>)?)"
                  r"\s*\(\s*(?:BoardID)?\.(\w+)\s*\)")
IMPORT = re.compile(r"(?m)^\s*(@testable\s+)?(?:@_spi\(\w+\)\s+)*import\s+(\w+)")


def sources():
    files = subprocess.check_output(["git", "ls-files", "-z", "--cached", "--others",
                                     "--exclude-standard", "--", *SWIFT], cwd=ROOT)
    return sorted({ROOT / f for f in files.decode().split("\0") if f and (ROOT / f).is_file()})


def code(text):
    # Bỏ chuỗi và comment trước khi tìm khai báo, giữ số dòng cho thông báo.
    return re.sub(r'""".*?"""|"(?:\\.|[^"\\])*"|//[^\n]*|/\*.*?\*/',
                  lambda m: " " + "\n" * m[0].count("\n"), text, flags=re.S)


def target(path):
    parts = path.parts
    if parts[:3] == ("Example", "submodules", "Tests"):
        return "ExampleFeatureTests"
    if parts[:2] == ("Example", "submodules") and len(parts) >= 5:
        return parts[2] + ("Plugins" if parts[3] == "Sources" else "")
    if parts[0] == "Example":
        return "Boardy_Tests" if parts[1] == "Tests" else "Boardy_Example"
    if parts[0] == "Sources" and len(parts) >= 3:
        return parts[1]
    return parts[0] if len(parts) > 1 else "."


def declarations(src):
    for match in PORT.finditer(src):
        init = INIT.match(src, match.end())
        if init:
            prefix = src[:match.start()]
            last_extension = prefix.rsplit("extension BoardPort", 1)
            exported = len(last_extension) == 2 and last_extension[0].rstrip().endswith("public")
            public = prefix.rstrip().endswith("public") or (exported and not re.search(
                r"\b(?:internal|private|fileprivate)\s*$", prefix))
            yield init[1], match[1], public


def rules(bindings):
    config = {}
    for identifier, port in sorted(bindings):
        ref = r"(?:(?:Boardy\s*\.\s*)?BoardID\s*)?\.\s*" + re.escape(identifier) + r"\b"
        calls = [
            r"\b(activation|matchedFlow|interaction|ioDestination|actionFlow)\s*\(\s*" + ref + r"(?=\s*[,\)])",
            r"\b(registerBoard|BoardRegistration)\s*\(\s*" + ref + r"(?=\s*[,\)])",
            r"\b(activateBoard)\s*\(\s*identifier\s*:\s*" + ref,
        ]
        if identifier != port:
            member = r"\.\s*(" + re.escape(identifier) + r")\b"
            calls.extend([member + r"\s*->>", r"->>\s*(?:BoardID\s*)?" + member + r"(?!\s*->>)"])
        for index, regex in enumerate(calls):
            config[f"boardy_port_{identifier}_{index}"] = {
                "name": "BoardPort", "regex": regex, "capture_group": 1,
                "excluded_match_kinds": ["comment", "comment.mark", "comment.url", "doccomment", "string"],
                "message": f"ID .{identifier} đã có port .{port}. Dùng port để compiler kiểm tra kiểu.",
                "severity": "warning",
            }
    return config


def lint(paths, root=ROOT):
    files = {path: code(path.read_text()) for path in paths}
    own, exported = defaultdict(set), defaultdict(set)
    for path, text in files.items():
        module = target(path.relative_to(root))
        for identifier, port, public in declarations(text):
            own[module].add((identifier, port))
            if public:
                exported[module].add((identifier, port))

    groups = defaultdict(list)
    for path, text in files.items():
        visible = own[target(path.relative_to(root))].copy()
        for match in IMPORT.finditer(text):
            visible.update(own[match[2]] if match[1] else exported[match[2]])
        if visible and any(identifier in text for identifier, _ in visible):
            groups[frozenset(visible)].append(str(path))

    warnings = []
    with tempfile.TemporaryDirectory() as tmp:
        config = Path(tmp, "boardy.yml")
        for bindings, files in groups.items():
            config.write_text(json.dumps({"only_rules": ["custom_rules"], "custom_rules": rules(bindings)}))
            result = subprocess.check_output(["swiftlint", "lint", "--quiet", "--no-cache",
                                              "--config", config, "--reporter", "json", *files])
            warnings.extend(json.loads(result))
    return warnings


# Client đã chuyển sang port. Không quét mã framework thực thi transport v1.
RAW_CALL = re.compile(
    r"\b(?:activateBoard|interactWithBoard|sendToMotherboard|ioDestination|matchedFlow|"
    r"actionFlow|activation|interaction|registerBoard|BoardRegistration|MainboardGenericDestination)"
    r"\s*(?:<[^{};]+>)?\s*\((?!\s*port\s*:)"
)


IO_TYPE = re.compile(r"\b(?:enum|struct|class|extension)\s+(\w+)\s*:\s*(?:Boardy\.)?(?:BoardIO|BlockTaskIO|ResultTaskIO)\b[^{]*\{")
ALIAS = re.compile(r"\btypealias\s+(\w+)\s*=\s*(?:(?:Swift\.)?Optional\s*<\s*)*([\w.]+)")
OLD_HOOK = re.compile(r"\bfunc\s+(?:activate|activationBarrier|interact)\s*\(\s*(?:withGuaranteedInput|guaranteedCommand)\b")


def erased_channels(text, aliases):
    for declaration in IO_TYPE.finditer(text):
        depth = 1
        end = declaration.end()
        while end < len(text) and depth:
            depth += (text[end] == "{") - (text[end] == "}")
            end += 1
        for match in ALIAS.finditer(text, declaration.end(), end):
            if match[1] not in ("Input", "Output", "Command", "Action", "Payload", "Success", "Failure"):
                continue
            name, visited = match[2], set()
            while name in aliases and name not in visited:
                visited.add(name)
                name = aliases[name]
            if name.removeprefix("Swift.") in ("Any", "AnyObject"):
                yield declaration[1], match


def unsafe_declarations(paths, root=ROOT):
    sources = {path: code(path.read_text()) for path in paths
               if target(path.relative_to(root)) not in ("Boardy_Tests", "ExampleFeatureTests")}
    aliases = defaultdict(dict)
    for path, src in sources.items():
        for alias in ALIAS.finditer(src):
            if alias[1] not in ("Input", "Output", "Command", "Action", "Success", "Failure", "Payload", "IO"):
                aliases[target(path.relative_to(root))][alias[1]] = alias[2]
    for path, text in sources.items():
        for io, match in erased_channels(text, aliases[target(path.relative_to(root))]):
            yield f"{path}:{text.count(chr(10), 0, match.start()) + 1}: error: {io}.{match[1]} chứa kiểu bị xóa"
        if path.relative_to(root).parts[0] != "Boardy" and re.search(r"\bTypedBoard\b", text):
            for match in OLD_HOOK.finditer(text):
                yield f"{path}:{text.count(chr(10), 0, match.start()) + 1}: error: Hook Guaranteed cũ trong TypedBoard"
        for match in re.finditer(r"\bimport\s+BoardyLegacy\b", text):
            if not (path.name.endswith("IOInterface.swift") and not PORT.search(text) and path.relative_to(root).parts[0] != "Boardy"):
                yield f"{path}:{text.count(chr(10), 0, match.start()) + 1}: error: BoardyLegacy chỉ dùng trong adapter v1"
        if path.relative_to(root).parts[:2] in (("Example", "Sources"), ("Example", "submodules")):
            for match in re.finditer(r"\.\s*(?:activate\s*\(\s*withOption|interact\s*\(\s*command)\s*:", text):
                yield f"{path}:{text.count(chr(10), 0, match.start()) + 1}: error: Dùng kênh typed của port"
            for match in RAW_CALL.finditer(text):
                yield f"{path}:{text.count(chr(10), 0, match.start()) + 1}: error: Client v2 gọi trực tiếp {match[0]}"
        for statement in re.finditer(r"((?:@(?:_spi\s*\(\s*\w+\s*\)|testable|_exported|_implementationOnly)\s*)+)import\s+Boardy\b", text):
            for match in re.finditer(r"@(?:_spi\s*\(\s*(\w+)\s*\)|testable)", statement[1]):
                group = match[1] or "testable"
                if group == "BoardPortDeclaration" and path.name.endswith("IOInterface.swift") and PORT.search(text):
                    continue
                line = text.count(chr(10), 0, statement.start() + match.start()) + 1
                yield f"{path}:{line}: error: Import {group} ngoài ranh giới IO"
        for match in PORT.finditer(text):
            if re.search(r"\b(?:Any|AnyObject)\b", text[match.end():].split(">", 1)[0]):
                yield f"{path}:{text.count(chr(10), 0, match.start()) + 1}: error: Port .{match[1]} chứa kiểu bị xóa"


def report(warnings):
    for warning in warnings:
        print("{file}:{line}:{character}: warning: {reason} ({rule_id})".format(**warning))


if __name__ == "__main__":
    paths = sources()
    report(lint(paths))
    errors = list(unsafe_declarations(paths))
    for error in errors:
        print(error)
    raise SystemExit(bool(errors))
