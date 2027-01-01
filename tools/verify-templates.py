"""Kiểm tra template đã cài với framework Debug simulator từ verify-boardy-v2.sh."""
import json
import os
import platform
import plistlib
import re
import shutil
import subprocess
import tempfile
import sys
from pathlib import Path

root = Path(__file__).resolve().parents[1]
os.environ["BOARDY_PATH"] = str(root)
products = root / ".build-local/example-app/Build/Products/Debug-iphonesimulator"
legacy_products = root / ".build-local/swiftpm-check/Build/Products/Debug-iphonesimulator"
swift = ["xcrun", "--sdk", "iphonesimulator", "swiftc", "-swift-version", "5",
         "-target", platform.machine() + "-apple-ios15.0-simulator", "-I", str(products)]
assert (products / "Boardy.swiftmodule").is_dir()
assert not (products / "BoardyLegacy.swiftmodule").exists()


def check(name, folder, emit=False, legacy=False):
    args = ["-emit-module", "-emit-module-path", str(tmp / (name + ".swiftmodule"))] if emit else ["-typecheck"]
    if legacy:
        args += ["-I", str(legacy_products)]
    subprocess.run(swift + ["-I", str(tmp), "-module-name", name] + args +
                   sorted(map(str, folder.rglob("*.swift"))), check=True)
    print("PASS", name, flush=True)


cli = [sys.executable, root / "tools/generate.py"]
commands = {}
for version in ("--v1", "--v2"):
    for entry in json.loads(subprocess.check_output(cli + [version, "list", "--json"])):
        key = Path(entry["template"]) / entry["variant"]
        commands[key] = entry["args"]


def render(folder, output, name, target):
    base = legacy_templates if legacy_templates in folder.parents else templates
    args = commands[folder.relative_to(base)].copy()
    args[args.index("Login")] = name
    args[args.index("--target") + 1] = target
    args[args.index("--output") + 1] = output
    subprocess.run(cli + args + ["--json"], check=True, stdout=subprocess.DEVNULL)
    for source in output.glob("*.swift"):
        text = source.read_text()
        assert "___" not in text and "<#" not in text, source


def check_component_communication():
    # Tracing chỉ được thêm khi điều tra lỗi. Không dùng nó để chọn đích nhận sự kiện.
    for folder in (root / "tools/templates", root / "Example/submodules"):
        for path in folder.rglob("*Board.swift"):
            text = path.read_text()
            for pattern in (r"\bwatch\s*\(\s*content:", r"\w*WatchedContent", r"\battachedObject\s*\(",
                            r"rootViewController\.dismiss\(", r"\w+Bus\.connect\(target: self\)"):
                assert not re.search(pattern, text), (path, pattern)
            if "dismissBus.connect" in text:
                assert "dismissBus.connectDismissal(of:" in text, path
                assert "Bus<(source: UIViewController, value:" in text, path
                assert "target.dismiss(" not in text and "popViewController(" not in text, path
                assert "dismissBus.transport(input:" in text, path
                assert text.index("dismissBus.connect") < text.index("motherboard.putIntoContext"), path
            if "Full UI Board.xctemplate" in str(path):
                assert text.count("dismissBus.connectDismissal(of: viewController)") == 1, path
                assert "func close(from source:" in text, path
                assert "dismissBus.transport(input: (source, isDone))" in text, path
                controller = next(path.parent.glob("*ViewController.swift")).read_text()
                assert "actionDelegate?.close(from: self, isDone: isDone)" in controller, path
                if path.parent.name.startswith("SwiftUI"):
                    view = next(path.parent.glob("*ContentView.swift")).read_text()
                    assert "interoperator.requestClose(isDone: true)" in view, path
                    assert "viewController?.requestClose(isDone: isDone)" in controller, path
                    assert "proxy.viewController = viewController" in next(path.parent.glob("*Builder.swift")).read_text(), path
            if path.parent.name.startswith("Attachable"):
                assert "guard activationID == requestedID" in text, path
    print("PASS ComponentCommunication")


subprocess.run([sys.executable, root / "tools/test_generate.py"], check=True)
check_component_communication()
with tempfile.TemporaryDirectory() as temp:
    tmp = Path(temp)
    # Kiểm tra kết quả đóng gói Xcode và scaffold độc lập.
    regenerated = tmp / "regenerated"
    subprocess.run([sys.executable, root / "tools/boardy_templates.py", regenerated], check=True)
    subprocess.run(["diff", "-qr", root / "tools/templates/v2", regenerated], check=True)
    assert not list((regenerated / "Xcode").rglob("*ServiceMap*"))
    assert not list((regenerated / "Module").rglob("*ServiceMap*"))
    templates = tmp / "Templates"
    module = tmp / "DADCheckout"
    module.mkdir()

    def install(*args):
        subprocess.run(["bash", root / "tools/install-template.sh", *args], check=True,
                       env=dict(os.environ, BOARDY_TEMPLATE_DIR=str(templates)))

    install("--v1")
    legacy_templates = tmp / "v1"
    shutil.copytree(templates, legacy_templates)
    fallback = (root / "tools/templates/v1/Bus+Source.swift").read_text()
    core_bus = (root / "Boardy/Core/Board/Bus+Source.swift").read_text()
    dismissal = (root / "Boardy/Core/Utils/UIViewController+Dismissal.swift").read_text()
    expected_bus = core_bus + dismissal.removeprefix("import UIKit\n")
    assert fallback == re.sub(r"^(?:public|internal) extension ", "private extension ", expected_bus, flags=re.M)
    # Kiểm tra riêng với chữ ký connect cũ để API v2 không che lỗi của bản tương thích.
    legacy_bus = tmp / "LegacyBus"
    legacy_bus.mkdir()
    (legacy_bus / "Screen.swift").write_text("""
import UIKit
final class Bus<Input> {
    func connect<Target>(target: Target, handler: @escaping (Target, Input) -> Void) {}
}
func bind(_ screen: UIViewController, bus: Bus<(source: UIViewController, value: Bool)>) {
    bus.connectDismissal(of: screen) { _ in }
}
""" + fallback)
    check("LegacyBus", legacy_bus)
    expected = tmp / "expected-v1"
    shutil.copytree(root / "tools/templates/v1/Xcode", expected)
    for board in (expected / "Full UI Board.xctemplate").glob("*/*Board.swift"):
        board.write_text(board.read_text() + "\n" + fallback)
    subprocess.run(["diff", "-qr", expected, legacy_templates], check=True)
    unrelated = templates / "Other.xctemplate"
    unrelated.mkdir()
    marker = unrelated / "keep"
    marker.write_text("keep")
    io = templates / "Boardy v2 IO Interface.xctemplate"
    for flags in [(), ("--v2",)]:
        io.mkdir(exist_ok=True)
        (io / "ServiceMap+Old.swift").touch()
        (io / "PublicwithServiceMap").mkdir()
        install(*flags)
        assert marker.read_text() == "keep"
        subprocess.run(["diff", "-qr", "-x", unrelated.name, regenerated / "Xcode", templates], check=True)
    for source in regenerated.rglob("*"):
        if source.suffix in (".swift", ".plist"):
            assert "ServiceMap" not in source.read_text(), source
    print("PASS Upgrade")
    legacy_module = tmp / "legacy"
    legacy_module.mkdir()
    subprocess.run(["bash", root / "tools/init-module.sh", "--v1", "DADCheckout"], cwd=legacy_module, check=True)
    assert "BoardPort" not in (legacy_module / "IO/Interface/CheckoutIOInterface.swift").read_text()
    for relative, map_name in (("IO/Shared/CheckoutServiceMap.swift", "DADCheckout"),
                               ("Sources/Components/DADCheckoutPluginsServiceMap.swift", "DADCheckoutPlugins")):
        source = (legacy_module / relative).read_text()
        assert f"class {map_name}ServiceMap: ServiceMap" in source
        assert f"var mod{map_name}: {map_name}ServiceMap" in source
    for source in legacy_module.rglob("*.swift"):
        assert "___VARIABLE_" not in source.name + source.read_text(), source
        assert "__DAD__" not in source.read_text(), source

    subprocess.run(["bash", root / "tools/init-module.sh", "DADCheckout"], cwd=module, check=True)
    init = ["bash", root / "tools/init-module.sh"]
    explicit = tmp / "Explicit v2"
    explicit.mkdir()
    subprocess.run(init + ["--v2", "DADCheckout"], cwd=explicit, check=True)
    subprocess.run(["diff", "-qr", module, explicit], check=True)
    assert subprocess.run(init + ["DADCheckout"], cwd=module, capture_output=True).returncode != 0
    for source in module.rglob("*"):
        if source.is_file():
            assert "___" not in source.name + source.read_text(), source
    manifest = json.loads(subprocess.check_output(["swift", "package", "dump-package"], cwd=module))
    assert {p["name"] for p in manifest["products"]} == {"DADCheckout", "DADCheckoutPlugins"}
    assert {t["path"] for t in manifest["targets"]} == {"IO", "Sources"}
    assert Path(manifest["dependencies"][0]["fileSystem"][0]["path"]).resolve() == root
    assert len(list(module.glob("*.podspec"))) == 2
    print("PASS ModuleScaffold")
    for kind in ("spm", "cocoapods"):
        app = tmp / ("Starter " + kind)
        subprocess.run(["bash", root / "tools/init-project.sh", "--" + kind, app], check=True)
        project = app / "Starter.xcodeproj/project.pbxproj"
        subprocess.run(["plutil", "-lint", project], check=True)
        assert (app / "Podfile").exists() == (kind == "cocoapods")
        for feature in ("Checkout", "Receipt"):
            assert (app / f"Modules/{feature}/IO/Interface/{feature}IOInterface.swift").exists()
            assert (app / f"Modules/{feature}/{feature}Plugins.podspec").exists()
        for file in app.rglob("*"):
            if file.is_file():
                assert "___BOARDY_PATH___" not in file.read_text(), file
        print("PASS Starter", kind)
    assert len(list(templates.glob("Boardy v2 *.xctemplate"))) == 4
    for path in templates.glob("Boardy v2 *.xctemplate"):
        opts = plistlib.loads((path / "TemplateInfo.plist").read_bytes())["Options"]
        for opt in opts:
            assert opt.get("Name", "").isascii() and opt.get("Description", "").isascii(), opt
        assert any(opt["Identifier"] == "portName" for opt in opts)
        if path.name.endswith("Module Integration.xctemplate"):
            assert any(opt["Identifier"] == "interfaceModuleName" for opt in opts)
    api = tmp / "Shop"
    render(io / "Public", api, "Login", "Shop")
    check("Shop", api, True)
    client = tmp / "Client"
    client.mkdir()
    (client / "Use.swift").write_text("""
import Boardy
import Shop
func run(_ main: any FlowMotherboard) {
    main.io(.login).activation.activate()
}
""")
    check("Client", client)
    # Client của template không được lấy ID hoặc chọn lại kiểu qua BoardPort.
    for expression, diagnostic in [
        ("BoardID.pubLogin", "inaccessible"),
        ("main.io(.login).activation.destinationID", "has no member"),
    ]:
        file = tmp / "Bypass.swift"
        file.write_text(f"import Boardy\nimport Shop\nfunc bad(_ main: any FlowMotherboard) {{ _ = {expression} }}")
        result = subprocess.run(swift + ["-I", str(tmp), "-typecheck", str(file)], capture_output=True, text=True)
        if not result.returncode or diagnostic not in result.stderr:
            raise SystemExit(f"Kiểm tra {expression} thất bại: {result.stderr}")
    print("PASS ClientBoundary")
    old = tmp / "LegacyIO"
    render(legacy_templates / "IO Interface.xctemplate/Public", old, "Old", "LegacyIO")
    accessor = next(old.glob("*IOInterface.swift"))
    accessor.write_text(accessor.read_text().replace("import Boardy", "import Boardy\nimport BoardyLegacy"))
    check("LegacyIO", old, legacy=True)
    bad = client / "Wrong.swift"
    bad.write_text("import Boardy\nimport Shop\nfunc invalid(_ m: any FlowMotherboard) { m.io(.login).activation.activate(with: 42) }")
    result = subprocess.run(swift + ["-I", str(tmp), "-typecheck", str(bad)], capture_output=True, text=True)
    if result.returncode == 0 or "cannot convert value of type 'Int'" not in result.stderr:
        raise SystemExit("Fixture sai input không trả lỗi mong đợi: " + result.stderr)
    print("PASS WrongInput")
    for index, folder in enumerate(sorted(io.glob("*/*IOInterface.swift"))):
        variant = folder.parent
        dest = tmp / ("Interface" + str(index))
        render(variant, dest, "Cart", "Shop")
        if "only" in variant.name:
            render(io / (variant.name.split()[0] + " InOut only"), dest, "Cart", "Shop")
        check(dest.name, dest)
    assert len(list(io.glob("*/*IOInterface.swift"))) == 7
    ui = templates / "Boardy v2 Full UI Board.xctemplate"
    options = plistlib.loads((ui / "TemplateInfo.plist").read_bytes())["Options"]
    boxes = [opt for opt in options if opt["Type"] == "checkbox"]
    assert [opt["Identifier"] for opt in boxes] == ["useInterfaceModule", "useStoryboard"]
    assert boxes[1]["Default"] == "false"
    assert boxes[1]["RequiredOptions"] == {"architecture": ["MVC", "VIP"]}
    for architecture in ("MVC", "VIP", "SwiftUI"):
        for suffix in ("", "useInterfaceModule"):
            for resource in ([""] if architecture == "SwiftUI" else ["", "useStoryboard"]):
                variant = ui / (architecture + suffix + resource)
                builder = next(variant.glob("*Builder.swift")).read_text()
                resources = [f for f in variant.iterdir() if f.suffix in (".xib", ".storyboard")]
                assert len(resources) == int(bool(resource)), variant
                if resource:
                    assert "UIStoryboard(" in builder
                    scene = tmp / "Scenes" / variant.name / "CartViewController.storyboard"
                    render(variant, scene.parent, "Cart", "Store")
                    subprocess.run(["xcrun", "ibtool", "--compile", tmp / (variant.name + ".storyboardc"),
                                    "--minimum-deployment-target", "15.0", scene], check=True)
                else:
                    assert "UIStoryboard" not in builder and "Bundle.module" not in builder
                    assert "ViewController(" in builder
    print("PASS UIResources")
    for kind, count in (("Full UI Board", 10), ("Non-UI Board", 13)):
        assert len(list(templates.glob(f"Boardy v2 {kind}.xctemplate/*/*Board.swift"))) == count
        for variant in sorted((templates / ("Boardy v2 " + kind + ".xctemplate")).iterdir()):
            if not variant.is_dir():
                continue
            external = "useInterfaceModule" in variant.name
            key = variant.name.replace(" ", "")
            dest = tmp / key
            render(variant, dest, "Login" if external else "Cart", "Store")
            source = next(dest.glob("*Board.swift")).read_text()
            assert "static func registration(" in source and "-> ActivatableBoard" not in source
            assert "GuaranteedCommandBoard" not in source and "withGuaranteedInput" not in source
            if "final class " in source:
                assert "TypedBoard" in source and "typealias IO =" in source
            custom_io = variant.name in ("Single TaskuseInterfaceModule", "Single Result TaskuseInterfaceModule", "Block TaskuseInterfaceModule")
            if custom_io:
                task = variant.name.split("useInterfaceModule")[0]
                task_io = tmp / (key + "IO")
                render(io / ("Public " + task), task_io, "Login", "Shop")
                check("Shop", task_io, True)
            if external and any("static func registration(" in f.read_text() for f in dest.glob("*Board.swift")):
                render(templates / "Boardy v2 Module Integration.xctemplate", dest, "Login", "Store")
            check("Example" + key, dest)
            if custom_io:
                check("Shop", api, True)
    for spec in module.glob("*.podspec"):
        assert 's.ios.deployment_target = "15.0"' in spec.read_text()
        assert '"~> 2.0"' in spec.read_text()
    check("DADCheckout", module / "IO", True)
    check("DADCheckoutPlugins", module / "Sources")
