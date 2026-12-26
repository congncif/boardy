# Bundled Boardy templates

`tools/install-template.sh` and `tools/init-module.sh` read the bundled sources here. Copy the entire tools directory to another Mac for offline installation or scaffolding. These operations require neither Git nor Python.

## Version 1 sources

- [Xcode](v1/Xcode) comes from [congncif/module-template at 892828b](https://github.com/congncif/module-template/tree/892828b9c003d1194fb044921000708345e00493/Templates).
- [Module](v1/Module) comes from [ifsolution/module-structure-template at 62e618b](https://github.com/ifsolution/module-structure-template/tree/62e618beba9900a26970deb722f12163c77c319f). Preserve its [license](v1/Module/LICENSE).

## Maintaining version 2

[v2/Xcode](v2/Xcode) contains four Boardy v2 templates. Both versions share the v1 Service Map template. [v2/Module](v2/Module) supplies the structure for `init-module.sh --v2`.

Change [boardy_templates.py](../boardy_templates.py), generate into an empty directory and compare before updating the bundled output. Run from the repository root.

```bash
out=$(mktemp -d)
python3 tools/boardy_templates.py "$out/v2"
diff -qr tools/templates/v2 "$out/v2"
```

[Template verification](../verify-templates.py) requires generated files to match the stored versions. SwiftFormat and application lint skip template data containing Xcode macros. See the [usage guide](../../docs/reference/templates.md).
