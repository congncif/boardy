#!/bin/bash
set -euo pipefail

SOURCE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/templates"
DESTINATION="${BOARDY_TEMPLATE_DIR:-$HOME/Library/Developer/Xcode/Templates/Project Templates/iOS/Application}"
case "$#:${1-}" in
    0:|1:--v2) version=v2 ;;
    1:--v1) version=v1 ;;
    *) echo "Cách dùng: $0 [--v1|--v2]" >&2; exit 2 ;;
esac

mkdir -p "$DESTINATION"
stage=$(mktemp -d "$DESTINATION/.boardy.XXXXXX")
trap 'rm -rf "$stage"' EXIT
cp -R "$SOURCE/$version/Xcode/"*.xctemplate "$stage/"

# Chỉ thay các gói Boardy đã biết. Chép đè từng file sẽ giữ lại biến thể cũ.
for template in "$SOURCE"/{v1,v2}/Xcode/*.xctemplate; do
    name=${template##*/}
    rm -rf "$DESTINATION/$name"
    if [[ -d "$stage/$name" ]]; then
        mv "$stage/$name" "$DESTINATION/"
    fi
done
echo "Đã cài template Boardy $version tại $DESTINATION"
