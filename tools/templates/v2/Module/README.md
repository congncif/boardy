# ___MODULE___

App liên kết cả `___MODULE___` và `___MODULE___Plugins`. Caller khác chỉ cần `___MODULE___`.
Cài `___FEATURE___LauncherPlugin()` trước `initialize()`. Sau khi root controller xuất hiện,
gọi `main.io(.___PORT___).activation.activate()`. Nút tiếp tục đóng màn hình và phát output `Void`.

SwiftPM dùng checkout Boardy local tại `___BOARDY_PATH___` tính từ đây.
CocoaPods dùng `:path` cho Boardy và cả hai pod của module.
Trước khi phát hành, thay URL example.com, tác giả và kiểm tra giấy phép trong hai podspec.
