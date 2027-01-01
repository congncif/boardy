# Từ điển tools

Chạy từ gốc checkout Boardy v2, trừ nơi ghi rõ. Đặt `export BOARDY_PATH="$PWD"` trước khi chuyển thư mục. [Bootstrap](../getting-started/bootstrap.md) có quy trình build và chạy hoàn chỉnh.

## Công cụ cho người làm app

| Công cụ | Mục đích | Lệnh mẫu |
|---|---|---|
| [init-project.sh](../../tools/init-project.sh) | Tạo project UIKit Starter, hai module và UI test ở đường dẫn mới | `bash tools/init-project.sh --spm ../StarterSPM` hoặc `bash tools/init-project.sh --cocoapods ../StarterPods` |
| [install-template.sh](../../tools/install-template.sh) | Thay các template Boardy cũ bằng bốn template Xcode v2 | `bash tools/install-template.sh` |
| [generate.py](../../tools/generate.py) | Sinh file theo từng tùy chọn của Xcode từ terminal | `python3 tools/generate.py list --json` |
| [init-module.sh](../../tools/init-module.sh) | Sinh hai target, một VIP Board, launcher, Package.swift và hai podspec trong thư mục hiện tại | `mkdir Checkout && (cd Checkout && bash "$BOARDY_PATH/tools/init-module.sh" Checkout)` |
| [template-path.sh](../../tools/template-path.sh) | Hàm dùng chung tính đường dẫn tương đối tới Boardy cho app và module | Được gọi qua `BOARDY_PATH=../boardy bash tools/init-project.sh --spm ../Shop` |

`init-module.sh [--v1|--v2] MODULE [PREFIX]` mặc định v2. Ví dụ `DADCheckout` với prefix mặc định `DAD` sinh module DADCheckout, DADCheckoutPlugins, kiểu CheckoutIO, port `.checkout` và CheckoutLauncherPlugin. Dùng `ACCheckout AC` cho prefix AC. Prefix chỉ bị bỏ ở đầu tên. Tên feature dùng UpperCamelCase. Giữ tên port duy nhất trong scope và tránh từ khóa Swift.

- `--v1` trên installer hoặc scaffold chỉ dành cho dự án cũ. Installer thay cả bộ. Sao lưu các gói đã tùy biến trước khi nâng cấp. Thử cài riêng bằng `BOARDY_TEMPLATE_DIR="$(mktemp -d)" bash tools/install-template.sh`.
- Sinh module trong thư mục trống. Di chuyển module sang vị trí mới thì kiểm tra đường dẫn Boardy trong Package.swift. Nếu chỉ sao chép `tools/`, đặt `BOARDY_PATH` trỏ tới checkout v2 trước khi sinh.
- Các podspec sinh ra phục vụ tích hợp local bằng `:path`. Thay metadata mẫu trước khi publish. Script không tải dependency. Chạy `pod install` ở thư mục Podfile hoặc resolve bằng Xcode cho SwiftPM.

## Sổ lệnh sinh file cho agent

Chạy từ gốc Boardy với Python 3.9+ và thư viện chuẩn. CLI đọc trực tiếp `tools/templates/<version>/Xcode`. Có thể chạy từ repo ứng dụng bằng `python3 "$BOARDY_PATH/tools/generate.py"`. Không cần mở Xcode, cài template hay tải dependency.

```bash
python3 tools/generate.py list
python3 tools/generate.py list --json
python3 tools/generate.py ui --help
python3 tools/generate.py ui Login --architecture vip --interface-module Authentication \
  --target AuthenticationPlugins --output Sources/Components/Microboards/Login --dry-run --json
```

`list --json` trả một mảng gồm `template`, `variant` và `args` cho từng biến thể. Mỗi `args` là một ví dụ độc lập để truyền sau `python3 tools/generate.py`. Chọn **một** dòng cho mỗi lần sinh, thay `Login`, `Shop`, `ShopPlugins` và `Generated` theo dự án. Dùng `--dry-run` để kiểm tra xung đột trước, bỏ cờ này để ghi file. Khi sinh hoặc xem trước, `--json` trả `files`, `tasks` và `dry_run`. Lỗi ghi ra stderr với exit code khác 0.

Mọi lệnh sinh cần `--target TARGET --output DIR`. Dùng tên Swift module thực tế của target vì tên này đi vào BoardID và storyboard. Thư mục được tạo nếu thiếu. Nếu bất kỳ file đích nào đã tồn tại, CLI từ chối cả lần sinh. V2 mặc định hạ chữ đầu tên feature để đặt port. Dùng cùng `--port signIn` ở cả IO, Board và launcher nếu đổi tên port.

| Lệnh v2 | Tùy chọn tương ứng trong Xcode |
|---|---|
| `io Login` | `--scope` mặc định `public`. Các giá trị khác gồm `internal`, `public-interface-only`, `public-inout-only`, `internal-interface-only`, `internal-inout-only`, `public-block-task`, `public-single-task`, `public-single-result-task` |
| `ui Login` | `--architecture mvc` mặc định, hoặc `vip`, `swiftui`. Thêm `--storyboard` cho MVC hoặc VIP. Thêm `--interface-module Authentication` khi IO thuộc target khác |
| `non-ui Sync` | `--kind block-task` mặc định, hoặc `single-task`, `single-result-task`, `flow`, `barrier`, `empty`, `attachable`. Tất cả trừ `barrier` nhận `--interface-module` |
| `integration Login` | `--interface-module Authentication` chỉ module chứa port, mặc định lấy tên feature. Chỉ tạo launcher nếu module chưa có |

Với UI và non-UI, bỏ `--interface-module` để sinh kèm IO nội bộ. Nếu tách IO cho task, ghép đúng loại, ví dụ `io Sync --scope public-single-result-task` với `non-ui Sync --kind single-result-task --interface-module Shop`. Xem [ví dụ tạo Login và cách hoàn thiện file](templates.md#dòng-lệnh).

**Dự án v1** dùng `python3 tools/generate.py --v1 list --json`. V1 có thêm `service-map --scope public` hoặc `internal-plugins-module` và `io Login --with-service-map` cho scope có interface. V1 dùng storyboard mặc định cho MVC và VIP, ghép extension Bus như installer, không nhận `--port`. Module Integration v1 giữ hai placeholder cho ID và factory để người triển khai điền.

## Bốn template Xcode

| Template | Dùng khi |
|---|---|
| Boardy v2 IO Interface | Khai báo BoardIO và port public hoặc internal |
| Boardy v2 Full UI Board | Tạo VIP, MVC hoặc SwiftUI. MVC và VIP có **Generate XIB / Storyboard** |
| Boardy v2 Non-UI Board | Tạo Board không có màn hình, task, barrier hoặc flow |
| Boardy v2 Module Integration | Tạo launcher cho module chưa có launcher. Module do init-module.sh sinh đã có launcher |

[Hướng dẫn từng trường](templates.md) · [Bài tập thêm Board](../getting-started/workflow.md)

## Kiểm thử và bảo trì

Các lệnh sau dùng cho contributor. Xcode phải có SDK iOS Simulator. SwiftLint phục vụ kiểm tra lint. `$LOGS` là đường dẫn **Logs** mà verify-boardy-v2.sh in ra.

| Công cụ | Mục đích | Lệnh mẫu |
|---|---|---|
| [verify-boardy-v2.sh](../../tools/verify-boardy-v2.sh) | Build Example, chạy XCTest, UI, coverage, contracts, fixture lỗi và lint | `bash tools/verify-boardy-v2.sh` |
| [boardy_templates.py](../../tools/boardy_templates.py) | Sinh Xcode v2 và đóng gói nguồn Module v2 vào thư mục mới | `python3 tools/boardy_templates.py "$(mktemp -d)/v2"` |
| [test_generate.py](../../tools/test_generate.py) | Kiểm tra CLI offline trên tất cả biến thể v1 và v2, kể cả từ chối ghi đè | `python3 tools/test_generate.py` |
| [verify-templates.py](../../tools/verify-templates.py) | So generator, nâng cấp installer, kiểm tra Starter, manifest, storyboard và typecheck Swift trên sản phẩm simulator từ bộ v2 | `python3 tools/verify-templates.py` |
| [verify-contracts.py](../../tools/verify-contracts.py) | Chạy các tình huống runtime trong tiến trình simulator riêng | `python3 tools/verify-contracts.py .build-local/swiftpm-check/Build/Products/Debug-iphonesimulator 15.0 'iPhone 17'` |
| [report-coverage.py](../../tools/report-coverage.py) | Đọc xcresult từ log package và Example, báo coverage theo target | `python3 tools/report-coverage.py "$LOGS"` |
| [check_ports.py](../../tools/check_ports.py) | Kiểm tra khai báo, tên port trong test và truy cập sai boundary | `python3 tools/check_ports.py` |
| [port_lint.py](../../tools/port_lint.py) | Thư viện phân tích port và tạo rule SwiftLint theo module | Dùng qua `python3 tools/check_ports.py` |
| [test_port_lint.py](../../tools/test_port_lint.py) | Chạy test cho checker | `python3 tools/test_port_lint.py` |

## Kiểm tra public API

Chọn thư mục tạm trống `out=$(mktemp -d)`. Biến `$BASE` trỏ tới file swiftinterface baseline theo [quy trình API](../api/BASELINE_PROVENANCE.md). Dùng cùng phương pháp sinh graph cho hai vế so sánh.

```bash
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
BASE=docs/api/Boardy-2.0.0.swiftinterface
xcodebuild build -workspace Example/Boardy.xcworkspace -scheme BoardyLegacy \
  -destination 'generic/platform=iOS Simulator' -derivedDataPath "$out/dd" \
  BUILD_LIBRARY_FOR_DISTRIBUTION=YES CODE_SIGNING_ALLOWED=NO
bash tools/capture-public-api.sh "$out/dd" "$out/Boardy.swiftinterface" "$out/binary.json"
bash tools/derive-api-graph.sh "$BASE" "$out/dd" "$out/base.json"
bash tools/derive-api-graph.sh "$out/Boardy.swiftinterface" "$out/dd" "$out/current.json"
bash tools/verify-public-api.sh "$BASE" "$out/base.json" "$out/Boardy.swiftinterface" "$out/current.json" "$out/report.md"
ruby tools/render-api-inventory.rb generate --api "$out/current.json" --output "$out/inventory.md"
```

[capture-public-api.sh](../../tools/capture-public-api.sh) chụp interface và graph từ binary. [derive-api-graph.sh](../../tools/derive-api-graph.sh) dựng graph từ interface. [verify-public-api.sh](../../tools/verify-public-api.sh) so sánh hai phiên bản. [render-api-inventory.rb](../../tools/render-api-inventory.rb) tạo hoặc kiểm tra bảng kê khai báo.
