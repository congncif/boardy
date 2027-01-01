#!/usr/bin/env python3
"""Sinh file Boardy trực tiếp từ các gói Xcode đi kèm tools."""
import argparse
import itertools
import json
import plistlib
import re
import shlex
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent / "templates"
TEMPLATES = {
    "io": "IO Interface",
    "ui": "Full UI Board",
    "non-ui": "Non-UI Board",
    "integration": "Module Integration",
    "service-map": "Service Map",
}
FLAGS = {
    "useInterfaceModule": "--interface-module",
    "useStoryboard": "--storyboard",
    "withServiceMap": "--with-service-map",
}
RESERVED = set("""associatedtype class deinit enum extension fileprivate func import init
inout internal let open operator private precedencegroup protocol public rethrows static
struct subscript typealias var break case catch continue default defer do else fallthrough
for guard if in repeat return switch throw where while as Any false is nil self Self super
throws true try _""".split())


def identifier(value):
    if not re.fullmatch(r"[A-Za-z_][A-Za-z0-9_]*", value) or value in RESERVED or "___" in value:
        raise argparse.ArgumentTypeError(f"Tên Swift không hợp lệ: {value!r}")
    return value


def output_directory(value):
    if not value.strip():
        raise argparse.ArgumentTypeError("Thư mục đích trống. Dùng . để ghi vào thư mục hiện tại.")
    return Path(value)


def slug(value):
    return value.lower().replace(" ", "-")


def selections(popup, boxes, flag):
    # Xcode ghép tên popup với các checkbox đã bật theo thứ tự trong plist.
    if not popup:
        yield ("", ()), "", []
        return
    for value in popup["Values"]:
        allowed = [b["Identifier"] for b in boxes
                   if value in b.get("RequiredOptions", {}).get(popup["Identifier"], [value])]
        for enabled in itertools.product((False, True), repeat=len(allowed)):
            checked = tuple(key for key, on in zip(allowed, enabled) if on)
            args = [flag, slug(value)]
            for key in checked:
                args.append(FLAGS[key])
                if key == "useInterfaceModule":
                    args.append("Shop")
            yield (slug(value), checked), value + "".join(checked), args


def configure(parser, version):
    commands = parser.add_subparsers(dest="command", required=True)
    listing = commands.add_parser("list", help="Liệt kê các tổ hợp tùy chọn với ví dụ Login")
    listing.add_argument("--json", action="store_true")
    catalog = []
    prefix = "Boardy v2 " if version == "v2" else ""
    for command, title in TEMPLATES.items():
        if command == "service-map" and version != "v1":
            continue
        template = ROOT / version / "Xcode" / f"{prefix}{title}.xctemplate"
        options = plistlib.loads((template / "TemplateInfo.plist").read_bytes())["Options"]
        sub = commands.add_parser(command, help=title, allow_abbrev=False)
        example = ["--" + version, command]
        if command != "service-map":
            sub.add_argument("name", type=identifier, help="Tên feature, ví dụ Login")
            example.append("Login")
        sub.add_argument("--target", required=True, type=identifier, help="Tên Swift target nhận file")
        sub.add_argument("--output", required=True, type=output_directory, help="Thư mục nhận file")
        sub.add_argument("--dry-run", action="store_true", help="Kiểm tra và liệt kê file, không ghi")
        sub.add_argument("--json", action="store_true", help="Trả danh sách file và việc cần hoàn thiện")
        if version == "v2":
            sub.add_argument("--port", type=identifier, help="Mặc định hạ chữ đầu của tên feature")
        if any(o["Identifier"] == "interfaceModuleName" for o in options):
            sub.add_argument("--interface-module", type=identifier, help="Module khai báo IO tách riêng")
            if command == "integration":
                example.extend(["--interface-module", "Shop"])
        popup = next((o for o in options if o["Type"] == "popup"), None)
        boxes = [o for o in options if o["Type"] == "checkbox"]
        flag = {"ui": "--architecture", "non-ui": "--kind"}.get(command, "--scope")
        if popup:
            sub.add_argument(flag, dest="choice", choices=list(map(slug, popup["Values"])),
                             default=slug(popup["Default"]), help="Mặc định %(default)s")
        for box in boxes:
            key = box["Identifier"]
            if key != "useInterfaceModule":
                sub.add_argument(FLAGS[key], dest=key, action="store_true")

        variants = {}
        for key, variant, flags in selections(popup, boxes, flag):
            variants[key] = variant
            public_io = command in ("io", "service-map") and variant.startswith("Public")
            target = "Shop" if public_io else "ShopPlugins"
            args = example + flags + ["--target", target, "--output", "Generated"]
            catalog.append(dict(template=template.name, variant=variant, args=args))
        sub.set_defaults(template=template, variants=variants, boxes=[b["Identifier"] for b in boxes])
    return catalog


def render(args, version):
    for directory in (args.output, *args.output.parents):
        if (directory.exists() or directory.is_symlink()) and not directory.is_dir():
            raise ValueError(f"Đường dẫn không phải thư mục: {directory}")
    name = getattr(args, "name", "")
    interface = getattr(args, "interface_module", None)
    if args.command == "integration":
        interface = interface or name
    if interface == args.target:
        raise ValueError("Module IO phải khác target đang import nó.")
    values = dict(vars(args), useInterfaceModule=bool(interface))
    checked = tuple(key for key in args.boxes if values[key])
    variant = args.variants.get((getattr(args, "choice", ""), checked))
    if variant is None:
        raise ValueError("Tổ hợp tùy chọn không có trong Xcode. Dùng list để xem các tổ hợp hợp lệ.")
    folder = args.template / variant
    port = ""
    if version == "v2":
        port = args.port or name[0].lower() + name[1:]
        if port in RESERVED:
            raise ValueError(f"{port!r} là từ khóa Swift. Chỉ định --port khác.")
    replacements = {"___FILEBASENAME___": name, "___TARGETNAME___": args.target,
                    "___VARIABLE_moduleName___": name, "___VARIABLE_portName___": port,
                    "___VARIABLE_interfaceModuleName___": interface or "",
                    "Created by ___FULLUSERNAME___ on ___DATE___.": "Generated by Boardy."}
    files = {}
    tasks = []
    for source in sorted(folder.iterdir()):
        if source.suffix not in (".swift", ".storyboard", ".xib"):
            continue
        filename = source.name
        text = source.read_text(encoding="utf-8")
        for token, value in replacements.items():
            filename = filename.replace(token, value)
            text = text.replace(token, value)
        text = text.replace("___FILENAME___", filename)
        if "___" in filename + text:
            raise ValueError(f"Biến Xcode chưa được thay trong {source}")
        if version == "v1" and args.command == "ui" and filename.endswith("Board.swift"):
            text += "\n" + (ROOT / version / "Bus+Source.swift").read_text(encoding="utf-8")
        for placeholder in re.findall(r"<#(.*?)#>", text):
            tasks.append(f"{filename}: {placeholder}")
            if placeholder in ("completion", "register flows", "activate"):
                text = text.replace(f"<#{placeholder}#>", f"// TODO: {placeholder}")
        destination = args.output / filename
        if destination.exists() or destination.is_symlink() or destination in files:
            raise ValueError(f"Từ chối ghi đè {destination}")
        files[destination] = text
    if not files:
        raise ValueError(f"Không có file nguồn trong {folder}")
    return files, tasks


def main(argv):
    common = argparse.ArgumentParser(add_help=False, allow_abbrev=False)
    common.set_defaults(version="v2")
    versions = common.add_mutually_exclusive_group()
    for version in ("v1", "v2"):
        versions.add_argument("--" + version, dest="version", action="store_const", const=version)
    settings, remaining = common.parse_known_args(argv)
    version = settings.version
    parser = argparse.ArgumentParser(description=__doc__, parents=[common], allow_abbrev=False)
    catalog = configure(parser, version)
    args = parser.parse_args(remaining)
    if args.command == "list":
        if args.json:
            print(json.dumps(catalog, ensure_ascii=False))
        else:
            print("Mỗi dòng là một ví dụ độc lập. Thay Login, Shop và thư mục đích trước khi chạy.")
            for entry in catalog:
                print(shlex.join(["python3", sys.argv[0], *entry["args"]]))
        return
    files, tasks = render(args, version)
    if not args.dry_run:
        args.output.mkdir(parents=True, exist_ok=True)
        created = []
        try:
            for path, text in files.items():
                with path.open("x", encoding="utf-8") as stream:
                    created.append(path)
                    stream.write(text)
        except OSError:
            for path in created:
                path.unlink(missing_ok=True)
            raise
    if args.json:
        print(json.dumps(dict(files=list(map(str, files)), tasks=tasks, dry_run=args.dry_run),
                         ensure_ascii=False))
    else:
        print(*files, sep="\n")
        for task in tasks:
            print("Cần hoàn thiện", task, file=sys.stderr)


if __name__ == "__main__":
    try:
        main(sys.argv[1:])
    except (OSError, ValueError) as error:
        sys.exit(f"Lỗi: {error}")
