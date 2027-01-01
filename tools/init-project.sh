#!/bin/bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
source "$SCRIPT_DIR/template-path.sh"
template="$SCRIPT_DIR/templates/Starter"
if [[ $# != 2 || ( "$1" != --spm && "$1" != --cocoapods ) ]]; then
    echo "Usage: $0 --spm|--cocoapods NEW_DIRECTORY" >&2
    exit 2
fi
kind=${1#--}
BOARDY_PATH="$(cd "${BOARDY_PATH:-$SCRIPT_DIR/..}" && pwd -P)"
export BOARDY_PATH
[[ -f "$BOARDY_PATH/Package.swift" && -f "$BOARDY_PATH/Boardy.podspec" ]] || {
    echo "Set BOARDY_PATH to a Boardy v2 checkout." >&2
    exit 1
}
mkdir -- "$2"
cd -- "$2"
cp -R "$template/$kind/Starter.xcodeproj" .
cp "$template/"*.swift .
if [[ "$kind" == cocoapods ]]; then
    cp "$template/Podfile" .
    config=Podfile
else
    config=Starter.xcodeproj/project.pbxproj
fi
escape=$(boardy_template_path)
sed -i '' "s|___BOARDY_PATH___|$escape|g" "$config"
for name in Checkout Receipt; do
    mkdir -p "Modules/$name"
    (cd "Modules/$name" && bash "$SCRIPT_DIR/init-module.sh" "$name")
done
echo "Created Starter in $PWD"
