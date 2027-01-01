# Activation and gateway barriers

Choose an **activation barrier** when the destination owns its prerequisite. Choose a **gateway barrier** when the application applies a shared policy across several boards.

## Activation barrier

In `activationBarrier(for:)`, return `nil` to proceed immediately or return a barrier from a registered checking board. This helper creates one for a string input.

```swift
import Boardy

enum AccountIO: BoardIO { typealias Input = String }

func makeCheck(_ main: any FlowMotherboard,
               port: BoardPort<AccountIO>,
               account: String) -> ActivationBarrier {
    main.io(port).activation.uniqueBarrier(scope: .mainboard, with: account)
}
```

- `barrier(scope:with:)` defaults to `.application`. Choose `.mainboard` for local scope. For a Void input, pass `with: ()` to the port activation.
- `uniqueBarrier(scope:with:)` requires Hashable input and distinguishes requests by value. Test two different accounts when access depends on account identity.
- Resolve both success and denial with `complete(true)` or `complete(false)`. An unresolved path can leave requests waiting. See [ActivatableBarrierBoardTests](../../Example/Tests/ActivatableBarrierBoardTests.swift).

Equal unique inputs can share a check. Distinct typed checks on the same service wait for separate completions, even if their input hashes match. When the checking board is removed explicitly, its current request is denied. A pending activation cannot move to a replacement target.

Nếu gateway của Board kiểm tra từ chối yêu cầu, activation barrier cũng từ chối yêu cầu đó và chuyển sang input tiếp theo. Ví dụ, khi kiểm tra tài khoản A bị từ chối, lần kiểm tra thành công cho B không thể mở lại A. Quyết định gateway đến sau khi Board bị gỡ cũng không được hủy yêu cầu của Board thay thế. Xem [PortBarrierTests](../../Example/Tests/PortTypeSafetyTests.swift).

## Gateway barrier

This registration uses a service that returns Bool. Configure the checking service to avoid recursively triggering its own gateway. Register the observer before the result can arrive.

```swift
import Boardy

enum CheckIO: BoardIO { typealias Output = Bool }

func makeGateway<IO: BoardIO>(for port: BoardPort<IO>, check: BoardPort<CheckIO>) -> GatewayBarrierRegistration {
    GatewayBarrierRegistration.register(for: port) { barrier, _ in
        barrier.motherboard.io(check).activation.activate()
    }.withFlowRegistration { barrier in
        barrier.motherboard.io(check).flow.addTarget(barrier) { target, allowed in
            target.complete(allowed)
        }
    }
}
```

Install the registration with `install(gatewayBarrier:)` before `initialize()`. Where the ID is visible, `install(gatewayBarrier: .exempt, for: id)` exempts a specific destination. A checking board may also return true from `shouldBypassGatewayBarrier()` when application policy permits.

[GatewayBarrierTests](../../Example/Tests/GatewayBarrierTests.swift) covers ordering, original input, denial, wildcards and exemptions. [BarrierBoard<IO>](component-kit.md) queues callbacks waiting for data and uses a separate activation protocol.
