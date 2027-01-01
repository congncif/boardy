# Template Boardy đi kèm repo

Các script Bash cài template và sinh module đọc dữ liệu local, không cần Git hay Python. Có thể sao chép cả thư mục tools sang máy Mac khác.

[CLI cho agent](../../docs/reference/tools.md#sổ-lệnh-sinh-file-cho-agent) dùng Python 3.9+ để sinh từng nhóm file trực tiếp từ Xcode template. Chạy `python3 tools/generate.py list --json` để tra tùy chọn và `python3 tools/test_generate.py` để đối chiếu với từng biến thể v1, v2. Khi sửa wizard, giữ `TemplateInfo.plist` đồng bộ với các thư mục biến thể.

## Giữ đồng bộ cách đóng UI

Sửa ViewController và Board của Full UI Board trong nguồn Xcode v1 rồi sinh lại v2. MVC và VIP gọi `requestClose(isDone:)`. SwiftUI chuyển cùng lệnh qua proxy giữ yếu hosting controller. Board nối `connectDismissal(of:)` trước khi present. Scaffold Module v2 có action riêng với payload `Void`. Xem [cách dùng và nâng cấp file đã sinh](../../docs/reference/templates.md#đóng-màn-hình-từ-full-ui-board).

`verify-templates.py` đối chiếu extension v1 với runtime, kiểm tra đường truyền nguồn từ view đến Board và typecheck các biến thể v2. [Kiểm tra dismissal](../../docs/reference/testing.md#kiểm-tra-dismissal) bao phủ cả hủy transition rồi thử lại.

## Nguồn v1

- [Xcode](v1/Xcode) lấy từ [congncif/module-template at 892828b](https://github.com/congncif/module-template/tree/892828b9c003d1194fb044921000708345e00493/Templates).
- [Module](v1/Module) lấy từ [ifsolution/module-structure-template at 62e618b](https://github.com/ifsolution/module-structure-template/tree/62e618beba9900a26970deb722f12163c77c319f). Giữ nguyên [giấy phép](v1/Module/LICENSE).

Bản Xcode v1 có điều chỉnh local cho delegate và bus ở Full UI Board và Attachable. Cài v1 bằng `bash tools/install-template.sh --v1` để ghép [extension private](v1/Bus+Source.swift) vào từng file Full UI Board. Bản này dùng chữ ký `connect(target:handler:)` của Bus cũ. Khi đổi [Bus](../../Boardy/Core/Board/Bus+Source.swift) hoặc [UIViewController](../../Boardy/Core/Utils/UIViewController+Dismissal.swift), cập nhật bản v1 tương ứng và chạy `python3 tools/verify-templates.py`. Khi đồng bộ upstream, giữ các thay đổi này để tránh sinh lại mã truy xuất controller từ tracing.

## Nguồn v2

- [Xcode](v2/Xcode) gồm bốn template tiếng Anh. Sửa [generator](../boardy_templates.py) khi đổi wizard. Service Map chỉ dành cho v1.
- [Module](v2/Module) là nguồn độc lập của [init-module.sh](../init-module.sh). Chỉnh trực tiếp Swift, Package.swift và podspec tại đây. Các biến `___MODULE___`, `___FEATURE___`, `___PORT___` và `___BOARDY_PATH___` được thay khi tạo module.
- [Starter](Starter) chứa hai project cho [init-project.sh](../init-project.sh), dùng chung AppDelegate và UI test. Script gọi init-module.sh cho Checkout và Receipt. Đặt `BOARDY_PATH` khi chạy từ bản sao tools nằm ngoài checkout.

Từ gốc repo, kiểm tra thay đổi trước khi đồng bộ Xcode. Generator sao chép Module v2 nguyên trạng.

```bash
out=$(mktemp -d)
python3 tools/boardy_templates.py "$out/v2"
diff -qr tools/templates/v2/Xcode "$out/v2/Xcode"
```

Sau khi đồng bộ, chạy `python3 tools/verify-templates.py` và [kiểm thử hai app Starter](../../docs/getting-started/bootstrap.md). Xem [từ điển tools](../../docs/reference/tools.md).
