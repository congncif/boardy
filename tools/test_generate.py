"""Kiểm tra CLI trực tiếp với template trong checkout, không cần Xcode."""
import json
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

TOOLS = Path(__file__).resolve().parent


class GenerateTests(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name)

    def cli(self, *args, error=False):
        result = subprocess.run([sys.executable, TOOLS / "generate.py", *args, "--json"],
                                cwd=self.root, capture_output=True, text=True)
        if error:
            self.assertNotEqual(result.returncode, 0)
            self.assertNotIn("Traceback", result.stderr)
            return
        self.assertEqual(result.returncode, 0, result.stderr)
        return json.loads(result.stdout)

    def test_catalog_covers_every_xcode_variant(self):
        for version in ("v2", "v1"):
            templates = TOOLS / "templates" / version / "Xcode"
            expected = {p.parent.relative_to(templates) for p in templates.rglob("*.swift")}
            catalog = self.cli("--" + version, "list")
            self.assertEqual(len(catalog), len(expected))
            for index, entry in enumerate(catalog):
                with self.subTest(version=version, entry=entry):
                    output = self.root / f"{version} {index}"
                    args = entry["args"]
                    target = args[args.index("--target") + 1]
                    args[args.index("--output") + 1] = output
                    result = self.cli(*args)
                    variant = Path(entry["template"]) / entry["variant"]
                    expected.remove(variant)
                    folder = templates / variant
                    filenames = {f.name.replace("___FILEBASENAME___", "Login")
                                 .replace("___TARGETNAME___", target)
                                 for f in folder.iterdir() if f.suffix in (".swift", ".storyboard")}
                    self.assertEqual({p.name for p in output.iterdir()}, filenames)
                    self.assertEqual(set(result["files"]), {str(output / f) for f in filenames})
                    for path in output.iterdir():
                        source = path.read_text()
                        self.assertNotIn("___", source)
                        if version == "v2":
                            self.assertNotIn("<#", source)
                        if path.suffix == ".storyboard":
                            module = f'customModule="{target}"' if version == "v2" else 'customModuleProvider="target"'
                            self.assertIn(module, source)
                            self.assertIn('customClass="LoginViewController"', source)
                        if version == "v1" and "ui" in args and path.name == "LoginBoard.swift":
                            self.assertTrue(source.endswith((templates.parent / "Bus+Source.swift").read_text()))
            self.assertFalse(expected)

    def test_preview_defaults_and_custom_port(self):
        args = ["io", "Login", "--target", "Shop", "--output", "IO"]
        preview = self.cli(*args, "--dry-run")
        self.assertFalse((self.root / "IO").exists())
        self.assertEqual(preview["files"], self.cli(*args)["files"])
        source = (self.root / "IO/LoginIOInterface.swift").read_text()
        self.assertIn('"pub.mod.Shop.Login"', source)
        self.assertIn("static var login:", source)
        self.cli("integration", "Login", "--target", "ShopPlugins", "--port", "signIn",
                 "--interface-module", "Shop", "--output", "Plugin")
        plugin = (self.root / "Plugin/LoginModulePlugin.swift").read_text()
        self.assertIn("import Shop\n", plugin)
        self.assertIn("port: .signIn", plugin)

    def test_invalid_options_never_write(self):
        for args in (["ui", "Login", "--architecture", "swiftui", "--storyboard"],
                     ["non-ui", "Login", "--kind", "barrier", "--interface-module", "Shop"],
                     ["io", "../Login"], ["io", "Login", "--port", "class"], ["io", "Class"],
                     ["io", "Login", "--with-service-map"], ["service-map"],
                     ["--v1", "io", "Login", "--scope", "internal-inout-only", "--with-service-map"]):
            with self.subTest(args=args):
                self.cli(*args, "--target", "Store", "--output", "out", error=True)
                self.assertFalse((self.root / "out").exists())

    def test_reports_unfinished_flow(self):
        result = self.cli("non-ui", "Checkout", "--kind", "flow", "--target", "Store", "--output", ".")
        self.assertEqual(result["tasks"], ["CheckoutBoard.swift: register flows", "CheckoutBoard.swift: activate"])
        source = (self.root / "CheckoutBoard.swift").read_text()
        self.assertIn("// TODO: register flows", source)
        self.assertIn("// TODO: activate", source)

    def test_conflict_never_writes_other_files(self):
        last = self.root / "LoginViewController.swift"
        last.write_text("keep")
        for flags in ([], ["--dry-run"]):
            self.cli("ui", "Login", "--target", "Shop", "--output", ".", *flags, error=True)
            self.assertEqual(list(self.root.iterdir()), [last])
            self.assertEqual(last.read_text(), "keep")

    def test_empty_output_is_not_current_directory(self):
        for flags in (["--dry-run"], []):
            with self.subTest(flags=flags):
                self.cli("io", "Login", "--target", "Shop", "--output", "", *flags, error=True)
                self.assertEqual(list(self.root.iterdir()), [])


if __name__ == "__main__":
    unittest.main()
