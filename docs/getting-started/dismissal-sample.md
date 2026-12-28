# Kiểm tra dismissal trên iPad

[Sample](../../Example/Sources/Samples/DismissalSample.swift) mở ba sheet trên nền Root xanh đậm. Hãy quan sát đồng thời nội dung sheet và vùng nền bên ngoài. Khi cần đóng nhiều lớp, Boardy chụp toàn bộ `UIWindow` đang chứa C, kể cả vùng bên ngoài sheet. Các cửa sổ khác của ứng dụng nằm ngoài snapshot.

## Chạy trong Xcode

1. Mở [BoardyExample.xcodeproj](../../Example/SwiftPM/BoardyExample.xcodeproj), chọn **Boardy-Example-SPM** và một iPad Simulator. Để cửa sổ đủ rộng cho `formSheet` hiển thị một phần. Trên iPhone, sample dùng `pageSheet`.
2. Trong **Edit Scheme → Run → Arguments → Arguments Passed On Launch**, giữ dấu chọn ở `-BoardyDismissalSample` đã có sẵn. Bỏ chọn để chạy Dashboard.
3. Nhấn **Run**, chọn **Mở chuỗi A → B → C** rồi đợi C màu tím xuất hiện. Root present một navigation controller có A màu xanh lá làm root. A present B màu cam, B present C. Cả hai nút trên C đều gửi yêu cầu cho **A**.

## Đối chiếu hai đích đến

Bắt đầu mỗi lượt từ lần khởi chạy mới, khi **Snapshot count** bằng 0.

| Thao tác | Kết quả mong đợi | Snapshot count |
| --- | --- | --- |
| Tại C, chọn **Giữ A, đóng các context con** | `a.dismissChildContexts()` đưa C về A trong một lần mờ dần. B không lóe lên. | 1 |
| Tiếp tục tại A, chọn **Đóng toàn bộ về Root** | Chỉ còn một sheet. UIKit đóng navigation controller bằng transition gốc. | Vẫn là 1 |
| Chạy lại, tại C chọn **Đóng toàn bộ về Root** | `a.dismissContext()` đưa C thẳng về Root trong một lần mờ dần. Không thấy B hay A xuất hiện lần lượt. | 1 |

Trong lúc đóng nhiều lớp, phần nền bên ngoài sheet phải giữ nguyên cho tới khi bắt đầu hiệu ứng mờ 0,25 giây. Kiểm tra cả độ tối của nền và các mép sheet. Nếu thấy nền đổi theo từng lớp, ghi lại màn hình để xem từng khung hình. Dòng `viewDidAppear` đếm số lần UIKit gọi lifecycle. Snapshot chỉ che hình ảnh, nên callback trung gian vẫn có thể chạy.

## Xem ảnh trong test artifact

[Test UI](../../Example/SwiftPM/ExampleUITests/LogoutTests.swift) tự truyền launch argument và chạy hai thao tác đầu của bảng. Trong **Report navigator** của Xcode, mở test `testDismissalSampleCanCloseFormSheetChain` rồi xem ba attachment được giữ cả khi test thành công.

| Attachment | Nội dung |
| --- | --- |
| `formSheet-chain-before-dismiss` | C màu tím trên cùng. Trên iPad, có thể thấy mép cam của B và nền xanh lá của A. |
| `formSheet-chain-after-keeping-A` | A hiển thị dòng **Đã giữ Context A và đóng toàn bộ context con**. |
| `formSheet-chain-after-returning-root` | Root hiển thị **Snapshot count 1**. |

Để xuất ảnh từ terminal, chạy từ gốc repo. Chọn UDID của iPad từ lệnh đầu, nhất là khi có nhiều simulator trùng tên.

```bash
xcrun simctl list devices available
ipad_id='THAY_BANG_UDID_CUA_IPAD'
artifacts=$(mktemp -d /tmp/boardy-dismissal.XXXXXX)
xcodebuild test -project Example/SwiftPM/BoardyExample.xcodeproj \
  -scheme Boardy-Example-SPM -destination "platform=iOS Simulator,id=$ipad_id" \
  -parallel-testing-enabled NO \
  -only-testing:ExampleUITests/LogoutTests/testDismissalSampleCanCloseFormSheetChain \
  -resultBundlePath "$artifacts/Dismissal.xcresult"
xcrun xcresulttool export attachments --path "$artifacts/Dismissal.xcresult" \
  --output-path "$artifacts/attachments"
open "$artifacts/attachments"
```

`manifest.json` ánh xạ tên attachment với file và thiết bị. Test kiểm tra `snapshot.count.1` do `DismissalSampleWindow` cập nhật khi được gọi `snapshotView`. Ba ảnh là screenshot ở các mốc ổn định. Chúng không ghi lại snapshot nội bộ hay mọi khung hình chuyển cảnh. [DismissalContextTests](../reference/testing.md#kiểm-tra-dismissal) kiểm tra thêm kích thước, thứ tự lớp che, số lần mờ và thời điểm gỡ snapshot.
