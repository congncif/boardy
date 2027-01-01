#!/bin/bash

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
readonly SCRIPT_DIR
VERSION=v2
case "${1-}" in
    --v1|--v2) VERSION=${1#--}; shift ;;
esac
if (( $# < 1 || $# > 2 )); then
    echo "Usage: $0 [--v1|--v2] MODULE [PREFIX]" >&2
    exit 2
fi
NAME="${1:-}"
PREFIX="${2:-DAD}"

if [[ ! "$NAME" =~ ^[A-Za-z_][A-Za-z0-9_]*$ ]]; then
    echo "Invalid module name: use a Swift identifier (letters, digits, and underscores)" >&2
    exit 1
fi

if [[ ! "$PREFIX" =~ ^[A-Za-z_][A-Za-z0-9_]*$ ]]; then
    echo "Invalid module prefix: use a Swift identifier (letters, digits, and underscores)" >&2
    exit 1
fi

NO_PREFIX_NAME=${NAME#"$PREFIX"}
if [[ ! "$NO_PREFIX_NAME" =~ ^[A-Za-z][A-Za-z0-9_]*$ ]]; then
    echo "Expected a feature name starting with a letter after the prefix" >&2
    exit 1
fi

TEMPLATE="$SCRIPT_DIR/templates/$VERSION/Module"
for entry in IO Sources Package.swift "$NAME.podspec" "${NAME}Plugins.podspec" LICENSE README.md .gitignore; do
    if [[ -e "$entry" || -L "$entry" ]]; then
        echo "Refusing to overwrite $entry. Use an empty module directory." >&2
        exit 1
    fi
done
if [[ "$VERSION" == v2 ]]; then
    [[ -f "$TEMPLATE/Package.swift" ]] || { echo "Missing v2 template" >&2; exit 1; }
    source "$SCRIPT_DIR/template-path.sh"
    escape=$(boardy_template_path)
    port="$(tr '[:upper:]' '[:lower:]' <<<"${NO_PREFIX_NAME:0:1}")${NO_PREFIX_NAME:1}"
    render() {
        sed -e "s/___MODULE___/$NAME/g" -e "s/___FEATURE___/$NO_PREFIX_NAME/g" \
            -e "s/___PORT___/${port}/g" -e "s|___BOARDY_PATH___|$escape|g"
    }
    while IFS= read -r -d '' source; do
        target=$(printf '%s' "${source#"$TEMPLATE/"}" | render)
        mkdir -p "$(dirname "$target")"
        render < "$source" > "$target"
    done < <(find "$TEMPLATE" -type f ! -name .DS_Store -print0)
    echo "Created $NAME and ${NAME}Plugins (SwiftPM + CocoaPods)."
    exit 0
fi

cp -R "$TEMPLATE/." .
# Chỉ template v1 có map public và map riêng của plugin.
render_service_map() {
    local folder="$1" map="$2" filename="$3"
    local template="$folder/___VARIABLE_moduleName___ServiceMap.swift"
    sed -i '' "s/__DAD__/${map}/g; s/___VARIABLE_serviceMap___/mod${map}/g; s/___VARIABLE_moduleName___/${filename}/g" "$template"
    mv "$template" "$folder/${filename}ServiceMap.swift"
}
render_service_map IO/Shared "$NAME" "$NO_PREFIX_NAME"
render_service_map Sources/Components "${NAME}Plugins" "${NAME}Plugins"
sed -i '' "s/__DAD__/${NAME}/g" "__DAD__Plugins.podspec"
sed -i '' "s/__DAD__/${NAME}/g" "__DAD__.podspec"

mv __DAD__.podspec "${NAME}.podspec"
mv __DAD__Plugins.podspec "${NAME}Plugins.podspec"

mv "Sources/Resources/en.lproj/__DAD__.strings" "Sources/Resources/en.lproj/${NAME}.strings"
mv "Sources/Resources/vi.lproj/__DAD__.strings" "Sources/Resources/vi.lproj/${NAME}.strings"
mv "Sources/Resources/__DAD__.xcassets" "Sources/Resources/${NAME}.xcassets"

sed -i '' "s/__DAD__/${NAME}/g" "Sources/Components/CombineFlows/___VARIABLE_moduleName___Board.swift"
sed -i '' "s/__DAD__/${NAME}/g" "Sources/Integration/___VARIABLE_moduleName___ModulePlugin.swift"

sed -i '' "s/___VARIABLE_moduleName___/${NO_PREFIX_NAME}/g" "IO/Interface/___VARIABLE_moduleName___IOInterface.swift"
sed -i '' "s/___VARIABLE_moduleName___/${NO_PREFIX_NAME}/g" "IO/Interface/___VARIABLE_moduleName___InOut.swift"

mv "IO/Interface/___VARIABLE_moduleName___IOInterface.swift" "IO/Interface/${NO_PREFIX_NAME}IOInterface.swift"
mv "IO/Interface/___VARIABLE_moduleName___InOut.swift" "IO/Interface/${NO_PREFIX_NAME}InOut.swift"

sed -i '' "s/___VARIABLE_moduleName___/${NO_PREFIX_NAME}/g" "Sources/Integration/___VARIABLE_moduleName___ModulePlugin.swift"
sed -i '' "s/___VARIABLE_moduleName___/${NO_PREFIX_NAME}/g" "Sources/Components/CombineFlows/___VARIABLE_moduleName___Board.swift"

mv "Sources/Integration/___VARIABLE_moduleName___ModulePlugin.swift" "Sources/Integration/${NO_PREFIX_NAME}ModulePlugin.swift"
mv "Sources/Components/CombineFlows/___VARIABLE_moduleName___Board.swift" "Sources/Components/CombineFlows/${NO_PREFIX_NAME}Board.swift"

echo "✅ Initialized $NAME module successfully!"
