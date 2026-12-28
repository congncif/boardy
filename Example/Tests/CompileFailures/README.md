# Expected compilation failures

Each `*.swift.fixture` imports its own dependencies. Append `// expected-error {{cannot convert value of type}}` to the invalid line, choosing a distinctive diagnostic fragment. Add `expected-note` when the compiler emits a note.

Gate 3 runs the Swift frontend with `-verify` against the simulator SDK and freshly built framework. Unexpected diagnostics in the fixture fail the check. The `-verify-ignore-unrelated` flag skips diagnostics outside the fixture, such as notes on generic constraints inside the framework. Keep fixtures out of Compile Sources.

NominalFactory and NominalChannels deliberately use different service types with identical payloads. MissingHandlers checks activation, command enums and explicit Void signals. TypedPayloads checks output and action. ComponentContract checks wrapper input and command constraints. GuaranteedBypass ensures the four legacy conformances alone cannot satisfy typed registration.

NominalRouting covers invalid destinations, aliases and gateway inputs. RawTypedFactory rejects constructing a port specification from a raw specification, reaching private wrapper state and sending a Void signal to a Never command.

[PortForwarding](PortForwarding.swift.fixture) kiểm tra cả cách gọi tường minh trong `flow.handle` và cách chuyển tiếp bằng `flow.activate`. Khi nguồn phát String, compiler phải từ chối truyền thẳng giá trị đó tới đích nhận Int, nối Bus<Int> và chuyển tiếp qua Board phát Int. Lệnh truyền String vào command Bool cũng phải bị từ chối. Các port được truyền vào hàm dưới dạng tham số để kiểm tra như một client không có SPI khai báo.
