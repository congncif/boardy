# Login returns User

The [migration example](../../migrations/2.0.md) includes the IO declaration, factory and caller changes. [Authentication](../../../Example/submodules/Authentication/README.md) links to the implementation.

LoginIO uses Void input, User output, Never command and BoardFlowNoneAction. Subscribe before `main.io(.login).activation.activate()`. [testLoginPortObservesTheRegisteredSource](../../../Example/submodules/Tests/ExampleFeatureTests.swift) checks the launcher factory and uses the registered LoginBoard to deliver the same User through the typed port. Verify wrong input through the [port](../../../Example/Tests/CompileFailures/LoginWrongInput.swift.fixture).

[LoginIOInterface](../../../Example/submodules/Authentication/IO/Interface/Login/LoginIOInterface.swift) defines the public `BoardPort<LoginIO>` declaration. Callers use `main.io(.login)` directly, without a generated destination alias or ServiceMap extension.

## Từ Login đến màn gọi

[LoginInteractor](../../../Example/submodules/Authentication/Sources/Components/Microboards/Login/LoginInteractor.swift) cập nhật phiên đăng nhập rồi báo Presenter. View nhận kết quả qua `displaySuccess`, gọi `delegate?.userDidLogin(user, from: self)`. [LoginBoard](../../../Example/submodules/Authentication/Sources/Components/Microboards/Login/LoginBoard.swift) chuyển cặp nguồn và User vào `dismissBus`. `connectDismissal(of:)` so sánh nguồn với từng màn hình bằng `===`. Board phát User qua port sau khi đóng màn nguồn cùng các màn phía sau.

[Test hai lần activation](../../../Example/submodules/Tests/ExampleFeatureTests.swift) giữ cả hai màn hình sống, kiểm tra đích nhận, thời điểm trả output và việc giải phóng màn cũ. Xem [quy ước giao tiếp](../../getting-started/workflow.md#interface-giữa-board-và-component) cho VIP, MVC và SwiftUI.
