# Cài Boardy 2.0.0 vào ứng dụng iOS

Ưu tiên [Swift Package Manager](#swift-package-manager). Nếu ứng dụng đã dùng [CocoaPods](#cocoapods), chọn Git tag hoặc podspec JSON từ [GitHub Release 2.0.0](https://github.com/congncif/boardy/releases/tag/2.0.0). Chỉ dùng một nguồn Boardy cho ứng dụng và các module liên quan.

Boardy dùng UIKit, yêu cầu iOS 15+, Xcode 27+ và Swift tools 6.4. Thư viện dùng Swift 5 language mode. Ứng dụng có thể dùng Swift 5 hoặc Swift 6 language mode.

Nếu nâng từ 1.x, đọc [hướng dẫn chuyển đổi](../migrations/2.0.md) và build lại các module vì 2.0 thay đổi cả mã nguồn và ABI. Chỉ thêm `BoardyLegacy` cho target còn dùng API 1.x được hỗ trợ. Adapter này cần đúng phiên bản `Boardy` 2.0.0.

## Swift Package Manager

### Xcode

1. Chọn **File → Add Package Dependencies…** và nhập `https://github.com/congncif/boardy.git`.
2. Chọn **Exact Version**, nhập `2.0.0` rồi chọn **Add Package**.
3. Thêm product `Boardy` vào từng target có `import Boardy`. Nếu target dùng adapter, chọn thêm `BoardyLegacy` từ cùng package.

SwiftPM tự lấy `UIComposableCore` từ 2.0.1 đến dưới 3.0.0. Nếu ứng dụng cần renderer UIKit, xem [cấu hình UIComposable](../reference/compatibility.md#uicomposable-2x).

### Package.swift

Nếu quản lý dependency bằng manifest, thêm dòng sau vào mảng `dependencies` của `Package`.

```swift
.package(url: "https://github.com/congncif/boardy.git", exact: "2.0.0")
```

Trong `targets`, thêm product vào `dependencies` của target sử dụng Boardy. Thay `MyFeature` bằng tên target thực tế.

```swift
.target(
    name: "MyFeature",
    dependencies: [
        .product(name: "Boardy", package: "boardy"),
        // Chỉ thêm khi target còn dùng adapter 1.x.
        // .product(name: "BoardyLegacy", package: "boardy"),
    ]
)
```

Chạy `swift package resolve` tại thư mục chứa manifest hoặc để Xcode resolve khi build. Trong `Package.resolved` của ứng dụng, kiểm tra package `boardy` có version `2.0.0`. Hai product dùng chung một mục trong file này.

## CocoaPods

[CocoaPods Trunk ngừng nhận podspec mới từ 02/12/2026](https://github.com/CocoaPods/trunk.cocoapods.org/pull/616). Bản Boardy cuối trên Trunk là 1.63.0. Vì vậy, `pod 'Boardy', '2.0.0'` sẽ không tìm được phiên bản này dù đã cập nhật repo.

Chọn **một** trong hai cấu hình dưới đây. Thay `MyApp` bằng tên target và thay các dòng khai báo Boardy cũ nếu có. Cả hai cấu hình lấy `UIComposable/Core` từ Git tag 2.0.1 để có [bản sửa cho Swift 6.4](../reference/compatibility.md#uicomposable-2x).

### Git tag

```ruby
platform :ios, '15.0'

target 'MyApp' do
  pod 'UIComposable/Core', :git => 'https://github.com/congncif/UIComposable.git', :tag => '2.0.1'
  pod 'Boardy', :git => 'https://github.com/congncif/boardy.git', :tag => '2.0.0'
  # Chỉ thêm khi target còn dùng adapter 1.x.
  # pod 'BoardyLegacy', :git => 'https://github.com/congncif/boardy.git', :tag => '2.0.0'
end
```

### Podspec JSON

Hai file JSON đính kèm bản phát hành trỏ về cùng Git tag `2.0.0`. CocoaPods tải mã nguồn và build trong ứng dụng.

```ruby
platform :ios, '15.0'

target 'MyApp' do
  pod 'UIComposable/Core', :git => 'https://github.com/congncif/UIComposable.git', :tag => '2.0.1'
  pod 'Boardy', :podspec => 'https://github.com/congncif/boardy/releases/download/2.0.0/Boardy.podspec.json'
  # Chỉ thêm khi target còn dùng adapter 1.x.
  # pod 'BoardyLegacy', :podspec => 'https://github.com/congncif/boardy/releases/download/2.0.0/BoardyLegacy.podspec.json'
end
```

### Cài và kiểm tra phiên bản

1. Chạy `pod install` trong thư mục chứa `Podfile` rồi mở file `.xcworkspace`.
2. Trong `Podfile.lock`, kiểm tra `Boardy (2.0.0)`, `UIComposable/Core (2.0.1)` và `BoardyLegacy (2.0.0)` nếu đã thêm adapter. Mục `EXTERNAL SOURCES` phải khớp với Git hoặc URL podspec đã chọn.
3. Nếu lock còn giữ bản cũ, chạy `pod update Boardy UIComposable`. Thêm `BoardyLegacy` vào lệnh nếu target dùng adapter. Commit cả `Podfile` và `Podfile.lock`.

## Bước tiếp theo

Thêm `import Boardy` vào target và làm theo [ví dụ đầu tiên](../../README.md#quick-start). Nếu muốn tạo app mới bằng script, [Starter](bootstrap.md) dùng checkout local để đọc template và tham chiếu mã nguồn Boardy.
