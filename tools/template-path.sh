# Dùng chung cho init-module.sh và init-project.sh.
boardy_template_path() {
    local boardy base relative rest
    # Tính đường dẫn tương đối từ module tới checkout, kể cả khi tên thư mục có dấu cách.
    boardy=$(cd "${BOARDY_PATH:-$SCRIPT_DIR/..}" && pwd -P)
    base=$(pwd -P)
    relative=""
    while [[ "$boardy/" != "$base/"* && "$base" != / ]]; do
        base=$(dirname "$base")
        relative="../$relative"
    done
    rest=${boardy#"$base"}
    relative="${relative}${rest#/}"
    relative=${relative:-.}
    printf '%s' "$relative" | sed 's/[\\&|]/\\&/g'
}
