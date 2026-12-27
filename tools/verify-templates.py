"""Kiểm tra template đã cài với framework Debug simulator từ verify_boardy_v2.sh."""
import os
import platform
import plistlib
import re
import subprocess
import tempfile
import sys
from pathlib import Path

root = Path(__file__).resolve().parents[1]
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


def render(folder, output, name, target):
    output.mkdir(exist_ok=True)
    for source in folder.glob("*.swift"):
        text = source.read_text()
        for key, value in {"___VARIABLE_moduleName___": name, "___VARIABLE_portName___": name[0].lower()+name[1:],
                           "___TARGETNAME___": target, "___VARIABLE_interfaceModuleName___": "Shop"}.items():
            text = text.replace(key, value)
        # Xcode dành các vị trí này cho logic nghiệp vụ do người dùng điền.
        text = re.sub(r"<#(completion|activate|register flows)#>", "()", text)
        assert "___VARIABLE_" not in text and "<#" not in text, source
        (output / source.name.replace("___FILEBASENAME___", name)).write_text(text)


with tempfile.TemporaryDirectory() as temp:
    tmp = Path(temp)
    # So sánh bản lưu trong repo với kết quả sinh mới từ template v1.
    regenerated = tmp / "regenerated"
    subprocess.run([sys.executable, root / "tools/boardy_templates.py", regenerated], check=True)
    subprocess.run(["diff", "-qr", root / "tools/templates/v2", regenerated], check=True)
    assert not list((regenerated / "Xcode").rglob("*ServiceMap*"))
    assert not list((regenerated / "Module").rglob("*ServiceMap*"))
    templates = tmp / "Templates"
    module = tmp / "DADCheckout"
    module.mkdir()
    subprocess.run(["bash", root / "tools/install-template.sh"], check=True,
                   env=dict(os.environ, BOARDY_TEMPLATE_DIR=str(templates)))
    for legacy in (root / "tools/templates/v1/Xcode").glob("*.xctemplate"):
        subprocess.run(["diff", "-qr", legacy, templates / legacy.name], check=True)
    legacy_module = tmp / "legacy"
    legacy_module.mkdir()
    subprocess.run(["bash", root / "tools/init-module.sh", "DADCheckout"], cwd=legacy_module, check=True)
    assert "BoardPort" not in (legacy_module / "IO/Interface/CheckoutIOInterface.swift").read_text()
    for relative, map_name in (("IO/Shared/CheckoutServiceMap.swift", "DADCheckout"),
                               ("Sources/Components/DADCheckoutPluginsServiceMap.swift", "DADCheckoutPlugins")):
        source = (legacy_module / relative).read_text()
        assert f"class {map_name}ServiceMap: ServiceMap" in source
        assert f"var mod{map_name}: {map_name}ServiceMap" in source
    for source in legacy_module.rglob("*.swift"):
        assert "___VARIABLE_" not in source.name + source.read_text(), source
        assert "__DAD__" not in source.read_text(), source

    subprocess.run(["bash", root / "tools/init-module.sh", "--v2", "DADCheckout"], cwd=module, check=True)
    assert len(list(templates.glob("Boardy v2 *.xctemplate"))) == 4
    for path in templates.glob("Boardy v2 *.xctemplate"):
        opts = plistlib.loads((path / "TemplateInfo.plist").read_bytes())["Options"]
        assert any(opt["Identifier"] == "portName" for opt in opts)
        if path.name.endswith("Module Integration.xctemplate"):
            assert any(opt["Identifier"] == "interfaceModuleName" for opt in opts)
    io = templates / "Boardy v2 IO Interface.xctemplate"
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
    render(templates / "IO Interface.xctemplate/Public", old, "Old", "LegacyIO")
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
    for kind, count in (("Full UI Board", 6), ("Non-UI Board", 13)):
        assert len(list(templates.glob(f"Boardy v2 {kind}.xctemplate/*/*Board.swift"))) == count
        for variant in sorted((templates / ("Boardy v2 " + kind + ".xctemplate")).iterdir()):
            if not variant.is_dir():
                continue
            external = variant.name.endswith("useInterfaceModule")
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
