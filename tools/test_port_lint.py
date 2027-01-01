"""Chạy SwiftLint thật trên nguồn mẫu, không đưa ca sai vào Xcode target."""
import tempfile
import unittest
from pathlib import Path

from port_lint import lint, unsafe_declarations


class PortLintTests(unittest.TestCase):
    def test_imports_and_erased_channels(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            path = root / "Client.swift"
            path.write_text("@_spi(BoardyLegacy) import Boardy\n@_spi(BoardPortDeclaration) import Boardy\n"
                            "static var wrong: SimpleBoardPort<Any?, String> { .init(.id) }")
            self.assertEqual(len(list(unsafe_declarations([path], root))), 3)

    def test_strict_client_rejects_raw_ids_and_preserves_typed_calls(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            path = root / "Example/Sources/Client.swift"
            path.parent.mkdir(parents=True)
            path.write_text('''main.activateBoard(identifier: "known", withOption: 3)
main.activation(id, with: Int.self)
main.ioDestination(id)
board.sendToMotherboard(data: x)
main.io(.login).activation.activate()
producer.registerBoard(port: .login) { make($0) }
BoardRegistration(port: .login) { make($0) }
// main.interaction(.pubLogin)
''')
            errors = list(unsafe_declarations([path], root))
            self.assertEqual([int(error.split(":")[1]) for error in errors], [1, 2, 3, 4])

    def test_nominal_contracts_and_legacy_hooks(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            model = root / "Models.swift"
            model.write_text("typealias Hidden = Swift.AnyObject?")
            io = root / "EditorInOut.swift"
            io.write_text("enum EditorIO: BoardIO { typealias Input = Hidden }")
            board = root / "EditorBoard.swift"
            board.write_text("class Editor: Board, TypedBoard { func activate(withGuaranteedInput input: String) {} }")
            self.assertEqual(len(list(unsafe_declarations([model, io, board], root))), 2)
            io.write_text("enum EditorIO: BoardIO { typealias Input = String }")
            board.write_text("class Editor: Board, TypedBoard { typealias IO = EditorIO }")
            self.assertFalse(list(unsafe_declarations([model, io, board], root)))

    def test_wrapped_erasure_and_extension_conformances(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            models = root / "Model.swift"
            models.write_text("typealias Hidden = Optional<Swift.AnyObject>")
            io = root / "InOut.swift"
            io.write_text("enum DataIO {}\nextension DataIO: Boardy.BoardIO { typealias Input = Hidden }\n"
                          "enum OtherIO: BoardIO { typealias Command = Optional<Any> }")
            self.assertEqual(len(list(unsafe_declarations([models, io], root))), 2)

    def test_legacy_module_is_opt_in(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            client = root / "Client.swift"
            client.write_text("import BoardyLegacy\n@_spi(BoardyBridge) import Boardy")
            self.assertEqual(len(list(unsafe_declarations([client], root))), 2)
            adapter = root / "OldIOInterface.swift"
            adapter.write_text("import Boardy\nimport BoardyLegacy")
            self.assertFalse(list(unsafe_declarations([adapter], root)))

    def test_stacked_spi_import_cannot_hide_bridge(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            path = root / "ShopIOInterface.swift"
            path.write_text("@_spi(BoardyBridge) @_spi(BoardPortDeclaration) import Boardy\n"
                            "@testable import Boardy\nstatic var shop: SimpleBoardPort<Int, String> { .init(.shopID) }")
            self.assertEqual(len(list(unsafe_declarations([path], root))), 2)

    def test_calls_and_scope(self):
        with tempfile.TemporaryDirectory() as tmp:
            def write(relative, source):
                path = Path(tmp, relative)
                path.parent.mkdir(parents=True, exist_ok=True)
                path.write_text(source)
                return path

            interface = write("Example/submodules/Auth/IO/Input.swift", """
                public extension BoardPort where IO == LoginIO {
                    static var login: BoardPort<LoginIO> {
                        return .init(.pubLogin)
                    }
                }
                extension BoardPort {
                    static let local: SimpleBoardPort<Int, String> = .init(BoardID.modLocal)
                }
                // static var fake: SimpleBoardPort<Int, String> { .init(.old) }
            """)
            client = write("Example/Sources/Client.swift", """import Auth
main.activation(.pubLogin)
main.matchedFlow(BoardID.pubLogin)
main.interaction(
    .pubLogin
)
producer.registerBoard(.pubLogin) { id in make(id) }
BoardRegistration(.pubLogin) { id in make(id) }
main.activateBoard(identifier: .pubLogin, withOption: input)
main.ioDestination(.pubLogin)
main.registerFlowSteps(.pubLogin ->> .old)
main.registerFlowSteps(.old ->> .pubLogin)
main.io(.login).activation.activate(with: input)
main.activation(.old)
main.activation(.pubLogin, with: Int.self)
main.matchedFlow(.pubLogin, with: String.self)
main.interaction(.pubLogin, with: Void.self)
main.activation(.modLocal)
main.activation(.pubLoginExtra)
producer.registerBoard(port: .login) { id in make(id) }
// main.activation(.pubLogin)
/* main.activation(.pubLogin) */
let note = "main.activation(.pubLogin)"
main.serviceMap.auth.ioLogin.activation.activate()
main.activation(Boardy.BoardID.pubLogin, with: Any?.self)
let steps = .pubLogin ->> .old
let linked = .old ->> .pubLogin ->> .other
""")
            local = write("Example/submodules/Auth/IO/Local.swift", "main.activation(.modLocal)")
            unrelated = write("Example/submodules/Other/IO/Other.swift", "main.activation(.pubLogin)")
            tests = write("Example/Tests/Use.swift", "@testable import Auth\nmain.activation(.modLocal)")
            result = lint([interface, client, local, unrelated, tests], Path(tmp))
            self.assertEqual(sorted((Path(r["file"]).name, r["line"]) for r in result),
                             [("Client.swift", n) for n in [2, 3, 4, 7, 8, 9, 10, 11, 12, 15, 16, 17, 25, 26, 27]] + [("Local.swift", 1), ("Use.swift", 2)])
            self.assertTrue(all(r["severity"] == "Warning" for r in result))


if __name__ == "__main__":
    unittest.main()
