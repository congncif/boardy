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

# Boardy 1.x chưa có API lọc nguồn. Giới hạn extension trong từng file sinh ra.
if [[ "$version" == v1 ]]; then
    for board in "$stage/Full UI Board.xctemplate/"*/*Board.swift; do
        printf '\n' >> "$board"
        cat "$SOURCE/v1/Bus+Source.swift" >> "$board"
    done
fi

# Chỉ thay các gói Boardy đã biết. Chép đè từng file sẽ giữ lại biến thể cũ.
for template in "$SOURCE"/{v1,v2}/Xcode/*.xctemplate; do
    name=${template##*/}
    rm -rf "$DESTINATION/$name"
    if [[ -d "$stage/$name" ]]; then
        mv "$stage/$name" "$DESTINATION/"
    fi
done
echo "Đã cài template Boardy $version tại $DESTINATION"
