#!/bin/bash
set -euo pipefail

SOURCE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/templates"
DESTINATION="${BOARDY_TEMPLATE_DIR:-$HOME/Library/Developer/Xcode/Templates/Project Templates/iOS/Application}"
mkdir -p "$DESTINATION"
for template in "$SOURCE"/v1/Xcode/*.xctemplate; do
    target="$DESTINATION/$(basename "$template")"
    if [[ ! -e "$target" ]]; then cp -R "$template" "$target"; fi
done
for template in "$SOURCE"/v2/Xcode/*.xctemplate; do
    target="$DESTINATION/$(basename "$template")"
    mkdir -p "$target"
    cp -R "$template/." "$target/"
done
echo "Đã cài template Boardy tại $DESTINATION"
