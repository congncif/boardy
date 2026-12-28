"""Sinh template Xcode v2 từ v1 và đóng gói scaffold module độc lập."""
import plistlib
import re
import shutil
import sys
from pathlib import Path

NAME = "___VARIABLE_moduleName___"
PORT = "___VARIABLE_portName___"


def nominal_io(source, variant):
    scope = "public " if f"public typealias {NAME}Input" in source else ""
    protocol, fields = "BoardIO", []
    if variant.endswith("Block Task"):
        protocol = "BlockTaskIO"
        fields = ["Payload = Void", "Output = Void", "Input = BlockTaskParameter<Payload, Output>"]
    elif variant.endswith("Single Result Task"):
        protocol = "ResultTaskIO"
        fields = ["Success = Void", "Failure = Error", "Output = BoardResult<Success, Failure>"]
    elif variant == "Barrier":
        fields = ["Output = Void", "Input = BarrierRequest<Output>"]
    body = "".join(f"\n    {scope}typealias {field}" for field in fields)
    if fields:
        body += "\n"
    return source.split("// MARK: - Input")[0] + f"""{scope}enum {NAME}IO: {protocol} {{{body}}}

{scope}typealias {NAME}Input = {NAME}IO.Input
{scope}typealias {NAME}Output = {NAME}IO.Output
"""


def add_port(source, port):
    match = re.search(r"(public )?extension BoardID \{\s+static let (\w+): BoardID = [^\n]+\n}", source)
    if not match:
        raise ValueError("Không tìm thấy BoardID trong IOInterface")
    scope, identifier = match.groups()
    extra = f"""

{scope or ''}extension BoardPort where IO == {NAME}IO {{
    static var {port}: BoardPort<{NAME}IO> {{
        .init(.{identifier})
    }}
}}"""
    tail = re.sub(r"MainboardGenericDestination<[^>]+>", f"PortDestination<{NAME}IO>", source[match.end():])
    return source[:match.end()] + extra + tail


def nominal_board(text, port):
    text = re.sub(r"GuaranteedBoard, GuaranteedOutputSendingBoard, GuaranteedActionSendingBoard, GuaranteedCommandBoard \{\n(?:[ \t]+typealias .*\n){4}",
                  "TypedBoard {\n    typealias IO = " + NAME + "IO\n", text)
    text = re.sub(r"\n(?:    ///[^\n]*\n)?    func (?:activationBarrier|interact)\(.*\n", "\n", text)
    text = text.replace("withGuaranteedInput input: InputType", "with input: IO.Input")
    text = text.replace("override init(identifier: BoardID, producer:", "init(identifier: BoardID, producer:")
    component = re.search(r"(FlowBoard|BlockTaskBoard|ResultTaskBoard|TaskBoard|BarrierBoard)<[^>]+>", text)
    if component:
        kind = component[1]
        board = f"{kind}<{NAME}IO>"
        text = text.replace(component[0], board).replace("-> ActivatableBoard", "-> " + board)
        if kind == "BarrierBoard":
            text += f"""
enum {NAME}BoardFactory {{
    static func make(identifier: BoardID) -> {board} {{
        {board}(identifier: identifier)
    }}
}}
"""
        if kind != "FlowBoard":
            text += f"""
extension {NAME}BoardFactory {{
    static func make(identifier: BoardID, producer: any ActivatableBoardProducer) -> {board} {{
        make(identifier: identifier)
    }}
}}
"""
    elif f"final class {NAME}Board:" in text:
        builder = f"builder: {NAME}Builder(), " if "builder:" in text else ""
        text += f"""
enum {NAME}BoardFactory {{
    static func make(identifier: BoardID, producer: ActivatableBoardProducer) -> {NAME}Board {{
        {NAME}Board(identifier: identifier, {builder}producer: producer)
    }}
}}
"""
    else:
        return text
    return text + f"""
extension {NAME}BoardFactory {{
    static func registration(producer: any ActivatableBoardProducer) -> BoardRegistration {{
        BoardRegistration(port: .{port}) {{ id in
            make(identifier: id, producer: producer)
        }}
    }}
}}
"""


def seal_interface(source, name, port):
    source = source.replace("import Boardy", "@_spi(BoardPortDeclaration) import Boardy")
    source = source.replace("public extension BoardID", "extension BoardID")
    source = source.replace("MainboardGenericDestination<", "PortDestination<")
    # BoardPort is the complete public v2 entry point. Do not generate a
    # second destination accessor or a ServiceMap extension around it.
    return source.split("\n// MARK: - Interface", 1)[0].rstrip() + "\n"


def remove_service_map_files(root):
    """Keep ServiceMap compatibility in v1, while v2 emits only BoardPort."""
    for path in sorted(root.rglob("*"), reverse=True):
        if path.is_file() and ("ServiceMap" in path.name or "withServiceMap" in path.name):
            path.unlink()
        elif path.is_dir() and ("ServiceMap" in path.name or "withServiceMap" in path.name):
            shutil.rmtree(path)


def typed_launcher(source, port):
    source = source.replace(f"import {NAME}", "import ___VARIABLE_interfaceModuleName___")
    start = source.index(f"struct {NAME}ModulePlugin:")
    end = source.index(f"struct {NAME}URLOpenerPlugin:")
    source = source[:start] + source[end:]
    start = source.index("modulePlugins:")
    end = source.index("urlOpenerPlugins:", start)
    return source[:start] + f"""modulePlugins: [
                TypedModuleBuilderPlugin(port: .{port}) {{ id, _, local in
                    {NAME}BoardFactory.make(identifier: id, producer: local)
                }}
            ],
            """ + source[end:]


def upgrade(root, port):
    for storyboard in root.rglob("*.storyboard"):
        text = storyboard.read_text().replace('customModuleProvider="target"', 'customModule="___TARGETNAME___"')
        storyboard.write_text(text)
    for path in root.rglob("*.swift"):
        text = path.read_text().replace("import SiFUtilities\n", "")
        text = text.replace("        processingHandler: { $0.showDefaultLoading($0.isProcessing) }\n", "")
        text = text.replace("rootViewController.show(viewController)", "rootViewController.present(viewController, animated: true)")
        # V2 luôn present modal. Nhánh pop chỉ phục vụ show() của template v1.
        if "navigation.popViewController(animated: true)" in text:
            start = text.index("            if let navigation = target.navigationController")
            text = text[:start] + text[text.index("            target.dismiss(", start):]
        bundle = f"let bundle = Bundle(for: {NAME}ViewController.self)"
        text = text.replace(bundle, f"""#if SWIFT_PACKAGE
        let bundle = Bundle.module
        #else
        {bundle}
        #endif""")
        if path.name.endswith("InOut.swift"):
            text = nominal_io(text, path.parent.name)
        if (path.parent.name.endswith("useInterfaceModule") and NAME + "Input" in text
                and "import ___VARIABLE_interfaceModuleName___" not in text):
            text = "import ___VARIABLE_interfaceModuleName___\n" + text
        if path.name.endswith("IOInterface.swift"):
            text = seal_interface(add_port(text, port), NAME, port)
        elif path.name.endswith("ModulePlugin.swift"):
            text = typed_launcher(text, port)
        elif path.parent.name.startswith("SwiftUI") and path.name.endswith("Builder.swift"):
            text = text.replace("import UIKit", "import UIKit\nimport SwiftUI")
        elif path.name.endswith("Board.swift"):
            text = nominal_board(text, port)
        text = re.sub("Compatible with Boardy 1[.0-9]+ or later", "Boardy v2", text)
        path.write_text(re.sub(r"\n{3,}", "\n\n", text))


def add_storyboard_option(output, options):
    # Xcode ghép các Identifier được chọn theo thứ tự khai báo.
    options.append(dict(Identifier="useStoryboard", Name="Generate XIB / Storyboard",
                        Description="Generate a storyboard for MVC or VIP. Leave unchecked for programmatic UI.",
                        Type="checkbox", Default="false", NotPersisted=True,
                        RequiredOptions={"architecture": ["MVC", "VIP"]}))
    for storyboard in sorted(output.glob("*/*.storyboard")):
        variant = storyboard.parent
        for source in variant.glob("*.swift"):
            source.write_text(re.sub(r"[ \t]+$", "", source.read_text(), flags=re.M))
        shutil.copytree(variant, output / (variant.name + "useStoryboard"))
        storyboard.unlink()
        builder = next(variant.glob("*Builder.swift"))
        text = builder.read_text()
        start = text.index("        let nibName =")
        end = text.index("        viewController.actionDelegate", start)
        builder.write_text(text[:start] + f"        let viewController = {NAME}ViewController()\n" + text[end:])
        controller = next(variant.glob("*ViewController.swift"))
        controller.write_text(controller.read_text().replace(
            "\n    // MARK: IBOutlets / IBActions\n", "").replace(
            "    func setupView() {}", """    func setupView() {
        view.backgroundColor = .systemBackground
    }"""))


def generate_xcode(source, destination):
    for template in sorted(source.glob("*.xctemplate")):
        if template.name == "Service Map.xctemplate":
            continue  # Service Map chỉ có ở v1.
        output = shutil.copytree(template, destination / ("Boardy v2 " + template.name))
        info = output / "TemplateInfo.plist"
        config = plistlib.loads(info.read_bytes())
        config["Description"] = "Boardy v2 — " + template.stem
        config["Summary"] = "Create a Boardy v2 " + template.stem
        config["Options"] = [option for option in config.get("Options", [])
                             if option.get("Identifier") != "withServiceMap"]
        for option in config.get("Options", []):
            if option.get("Identifier") == "useInterfaceModule":
                option.update(Name="Use Interface Module", Description="Import an existing interface module.")
            if option.get("Identifier") == "interfaceModuleName":
                option["Description"] = "Name of the module declaring the port."
            if option.get("Identifier") == "scopeType":
                option["Values"] = [value for value in option.get("Values", [])
                                     if "ServiceMap" not in value]
        config["Options"].insert(1, dict(Identifier="portName", Name="Port Name",
            Description="Use the same lowerCamelCase name in both the interface and the plugin, e.g. login.",
            Type="text", NotPersisted=True, Required=True))
        if template.name == "Module Integration.xctemplate":
            config["Options"].append(dict(Identifier="interfaceModuleName", Name="Interface Module Name",
                Description="Module declaring the port, e.g. Authentication for Login.",
                Default=NAME, Type="text", NotPersisted=True, Required=True))
        if template.name == "IO Interface.xctemplate":
            scope = next(opt for opt in config["Options"] if opt["Identifier"] == "scopeType")
            for task in ("Block Task", "Single Task", "Single Result Task"):
                variant = "Public " + task
                scope["Values"].append(variant)
                shutil.copytree(output / "Public", output / variant)
                if task == "Single Result Task":
                    types = next((source / "Non-UI Board.xctemplate" / task).glob("*InOut.swift"))
                    (output / variant / types.name).write_text(
                        re.sub(r"^(typealias|enum) ", r"public \1 ", types.read_text(), flags=re.M))
        upgrade(output, PORT)
        remove_service_map_files(output)
        if template.name == "Full UI Board.xctemplate":
            add_storyboard_option(output, config["Options"])
        info.write_bytes(plistlib.dumps(config, sort_keys=False))


def generate(destination):
    source = Path(__file__).resolve().parent / "templates/v1"
    generate_xcode(source / "Xcode", destination / "Xcode")
    # Module v2 có manifest và mã nguồn riêng, độc lập với bộ v1.
    shutil.copytree(source.parent / "v2/Module", destination / "Module")


if __name__ == "__main__":
    generate(Path(sys.argv[1]))
