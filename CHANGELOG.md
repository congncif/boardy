# Changelog

All notable changes to Boardy are documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/).
Boardy follows the project versioning policy in
[`docs/reference/api-stability-1x.md`](docs/reference/api-stability-1x.md): a minimum-platform increase may ship in a
minor release, while source/API removals require a separately approved major update. This policy is
not strict Semantic Versioning.

## [Unreleased]

## [2.0.0]

[Migration from 1.x](docs/migrations/2.0.md) · [Examples by feature](docs/README.md)

### Breaking changes

- Giới hạn constructor `PortDestination` ở SPI khai báo port. Caller v2 dùng `main.io(.port)`.
- Chuyển `ServiceMap`, `serviceMap`, `link()`, selector completion và các kiểu IO raw sang `BoardyLegacy`.
- Specialize ComponentKit boards by service IO. Separate typed registry and flow operations from raw ID calls. Update custom producers and motherboards as described in the migration guide.
- Move supported 1.x selectors and destinations into the optional [BoardyLegacy](docs/reference/runtime-contract.md) module for SwiftPM and CocoaPods. The bridge uses Swift package access.
- Boardy 2.0 yêu cầu iOS 15+, Xcode 27+ và Swift tools 6.4. Framework tương thích với client ở cả Swift 5 và Swift 6 language mode trên compiler đó. CI kiểm chứng cả hai mode.
- Replace raw delivery callbacks with BoardDelivery. Rebuild all consumers.
- Limit port construction to the BoardPortDeclaration SPI in IO files. Migrated clients use PortDestination, PortActivation and PortFlow. Migrated example IDs are internal.
- Require typed factories to preserve supplied IDs. Reject incompatible registry replacements and attempts to remove typed contracts through raw IDs.

### Development

- `tools/init-module.sh` mặc định sinh module v2 với IO, VIP, launcher, Package.swift và hai podspec. Chọn `--v1` để giữ cấu trúc cũ.
- Đồng nhất nhãn của bốn template Xcode v2 bằng tiếng Anh.
- `tools/install-template.sh` mặc định thay v1 bằng v2 và dọn file ServiceMap cũ. Dùng `--v1` để cài lại bộ cũ.
- Full UI Board v2 mặc định dựng UI bằng code. MVC và VIP có thể chọn tạo thêm storyboard.
- Use SwiftPM for the Example app and default test gates. Keep the CocoaPods workspace as an independent compatibility check. Replace in-process trap interception with isolated simulator contract checks.

### Fixed

- Sửa `connectDismissal`, `dismissContext` và `dismissChildContexts` để không báo hoàn tất khi hủy interactive dismissal hoặc pop. Bus bỏ qua yêu cầu trùng trong lúc đóng và nhận lại yêu cầu sau khi hủy. Scaffold v2 giữ nút hoạt động để người dùng có thể thử lại.
- Sửa cảnh báo UIKit `Unbalanced calls to begin/end appearance transitions` khi đóng chuỗi modal toàn màn hình. Luồng nhiều modal hoặc kết hợp modal và pop giữ nguyên hình màn cuối rồi chuyển một lần sang đích. Các màn trung gian vẫn nhận callback lifecycle của UIKit dưới lớp che.
- Khi gateway từ chối một Board kiểm tra, activation barrier hủy đúng yêu cầu và tiếp tục hàng đợi. Kết quả muộn không thể kích hoạt yêu cầu đã bị từ chối hoặc hủy yêu cầu thay thế.

- Ignore duplicate or stale executor callbacks in TaskBoard and ResultTaskBoard. Load SwiftPM storyboards from the feature resource bundle with the correct controller module.
- Bind typed delivery and deferred activation to the original installation. Reject raw aliases and reentrant lookups that conflict with a typed service.
- Separate pending checks by request and compare unique barrier inputs by equality. Keep typed gateway data out of raw callbacks.

### Added

- Thêm [`MainOptionKey`](docs/getting-started/modules-and-plugins.md#mainoptionkey) để compiler kiểm tra kiểu cấu hình khi app gọi `options.with(Key.self, value)` và khi plugin đọc `options[Key.self]`. Khóa mới độc lập với `MainOptions.Key` và `MainOption`. Các API cũ giữ nguyên hành vi.
- Thêm [`makePlugin(for:id:onActivate:snapshot:)`](docs/guides/uicomposable.md) cho ComposableMotherboard. Plugin nhận output có kiểu, cập nhật snapshot trên MainActor và ngừng nhận dữ liệu khi bị gỡ. Màn hình dùng `connect(to:)` vẫn hoạt động sau khi bỏ cả hai lời gọi deprecated của UIComposable.
- Thêm [CLI sinh file cho agent](docs/reference/tools.md#sổ-lệnh-sinh-file-cho-agent) từ template Xcode v2 và v1. Hỗ trợ tra lệnh bằng JSON, xem trước và từ chối ghi đè file hiện có.
- Full UI Board cho MVC, VIP và SwiftUI thêm `requestClose(isDone:)`. Nút **Xong** trong SwiftUI chuyển yêu cầu qua proxy đến đúng hosting controller. Xem [cách cập nhật Board đã sinh](docs/reference/templates.md#cập-nhật-board-đã-sinh).
- Thêm [sample dismissal](docs/getting-started/dismissal-sample.md) với launch argument `-BoardyDismissalSample`. UI test lưu ba ảnh trong `.xcresult` để kiểm tra vùng ngoài sheet trên iPad.
- Thêm `Bus.connect(source:handler:)` để lọc theo danh tính nguồn và `connectDismissal(of:completion:)` để quay về context ngay trước màn nguồn. Hai API trên `UIViewController` là `dismissContext` (đóng cả nguồn) và `dismissChildContexts` (giữ nguồn). Mỗi lệnh chỉ chạy tối đa một animation và gọi completion khi đã về đích. Full UI Board và scaffold dùng chung API này. Cài lại template bằng `bash tools/install-template.sh` hoặc thêm `--v1` cho Boardy 1.x.
- Thêm `tools/init-project.sh` cho Starter dùng SwiftPM hoặc CocoaPods, kèm UI test và [hướng dẫn khởi đầu](docs/getting-started/README.md).
- Add `BoardIO`, `TypedBoard`, `BoardPort<IO>`, `PortIO<IO>`, `io(_:)` and `registerBoard(port:factory:)`. Registration checks nominal service identity even when every payload type matches.
- Check concrete factories before type erasure with `TypedModuleBuilderPlugin` and `BoardRegistration(port:constructor:)`.
- Add `BoardPortChain`, typed `->>` connections, `registerFlowSteps` overloads and `BoardPort.outputSpecification` for combined flows.
- Bundle offline v1 and v2 Xcode templates, `tools/init-module.sh --v2` and [generator checks](tools/verify-templates.py). Add SwiftLint rules for calls bypassing ports.

### Changed

- Nâng SwiftPM, Example và Starter lên [UIComposable 2.0.1](docs/reference/compatibility.md#uicomposable-2x) để loại cảnh báo `TaskLocal.withValue` trên Swift 6.4. Boardy chỉ kéo Core. App CocoaPods cần khai báo Git tag 2.0.1 trong Podfile để nhận bản sửa.
- Component báo sự kiện cho Board qua delegate. Board dùng bus có lọc đích để phản hồi. Template UI, Attachable và scaffold bỏ tracing mặc định. Khi cập nhật code gọi template UI, truyền nguồn vào `close(from:isDone:)` và truyền output vào `performCompletion(_:)`.
- Validate producer results before installation, protect aliases, scope typed actions by ID and prevent delivery replay across objects.
- Giữ ID của Login, CurrentUser, Logout, Dashboard và EmployeeManagement. [Case study Dashboard](docs/guides/board-port.md#case-study-dashboard) chuyển Output sang `DashboardIntent` và nối các nhánh tại plugin. EmployeeList vẫn là port nội bộ.

## [1.63.1] - 2026-08-03

Documentation and test coverage. **No shipped code changed** — a consumer already
on 1.63.0 is running byte-identical library code, and the captured
`.swiftinterface` is again identical to 1.62.0's. This release exists to record a
verification milestone, not to deliver a fix. It is a Git tag only; there is
nothing on the CocoaPods trunk to wait for.

### Verified

Every feature the documentation commits to now has a test asserting the contract
as written. The suite went from 112 tests to **189** and line coverage from
65.43% to **73.50%**, but the number that matters is that nine files which had
executed almost no lines are now covered — `GatewayBarrierRegistration.swift`
and `ServiceMap.swift` at 100%, `BoardFlow.swift` at 98.73%, `Flow.swift` at
98.28%, `ActivatableBarrierBoard.swift` at 92.79%, `AlertBoard.swift` at 91.84%,
`MotherboardType+Activate.swift` at 86.92%, `FLow+Variadic.swift` at 84.62% and
`FlowBoard.swift` at 66.67%.

The conditional gateway barrier, its three bypass routes, `FlowBoard`,
`AlertBoard`, `ServiceMap`, `registerBoards`, nested-flow scoping through
`mountContinuousMotherboard` and `attachContinuousMotherboard`, the flow
primitives the Example app already relied on, the four uncovered flow-
registration overloads and the `bindToBus:` / `sendOutputThrough:` composition
primitives are all now pinned by tests.

Four behaviours turned out to be correct but undocumented, so nothing held them
in place. All four are now asserted by a test, and none of them changed:

- `getGatewayBoard` installs two boards — the gateway and a private activation
  barrier — and resolving the gate retires both.
- `ObjectBox` stores a class weakly and a value type strongly, and every
  `target:` overload routes through it. `bindToBus:` therefore does not keep the
  caller's `Bus` alive: a `Bus` constructed inline at the registration site
  delivers nothing, with no error and no warning.
- `complete()` asks for the board's removal as it fires, so a completion flow
  reports once per board.
- `FlowBoard.allowBypassGatewayBarrier` defaults to `true`, so a `FlowBoard`
  bypasses the gateway barrier unless told otherwise.

### Changed

- `ServiceMap`'s doc comment carried two descriptions of the same type, one
  appended above the other. Reduced to one.
- The DocC landing page showed `rootViewController.show(screen)`, which is a
  SiFUtilities extension rather than UIKit — the same defect the independent
  review had filed against the README. Corrected to
  `show(screen, sender: nil)`.
- `README.md` gained an introduction section and links to
  `docs/getting-started/introducing-boardy.md`; the "Microservices" positioning was retired in
  favour of claims the code supports.

## [1.63.0] - 2026-08-02

Closes every P0 and P1 item from the 2026-08-01 independent review. No public
declaration was added, removed or renamed — the captured `.swiftinterface` is
byte-identical to 1.62.0 — but four defect fixes change observable behavior, so
this is a minor release rather than a patch.

### Fixed

- A barrier board registered a completion flow on its owner and removed itself
  when its gate completed, but nothing removed the flow. Reopening the same gate
  registered it again. Measured: five gate cycles took an owner from 4 flows to
  9. The stale handlers were `[weak self]` and did nothing, but every board
  message filtered all of them, so the cost was permanent and grew per cycle.
- A board that completed twice trapped on an assertion in `removeBoard` and
  crashed DEBUG builds. Two callbacks both firing, or an app calling
  `completer(id).complete()` while the board completes itself, was enough.
- Output from a removed board still drove the flow. Removal dropped the board
  from the list but left its `delegate` pointing at the motherboard, so an
  in-flight callback that still held the board could emit output afterwards,
  match the flow registered for its identifier, and activate the next board a
  second time.
- `BoardDestination` and `MainboardDestination` retained the board or
  motherboard they came from. Storing a destination on its own source — the
  shape the templates produce — was therefore a retain cycle, against the weak
  convention every other reference in the framework already followed.

### Changed

These follow from the fixes above. Nothing in the public API changed, but code
that depended on the old behavior will notice.

- A removed board is detached from its motherboard. A callback that still holds
  it can no longer send output through that motherboard; previously it could.
- Completing a board twice is a silent no-op with a DEBUG note, where it
  previously trapped in DEBUG and delivered the completion handler twice in
  release.
- A destination no longer keeps its source alive. Once the source is released
  the destination becomes inert: messages sent through it go nowhere rather than
  reaching a resurrected object.
- `Bus.transport` documents what it already did: a cable connected from inside a
  handler starts receiving from the next transport, not the current one. The
  iteration snapshot is now explicit rather than incidental.

### Added

- Tests: 73 to 112. All ten `registerCombinedFlow` overloads (one was covered),
  the `Composable` subsystem (nothing was covered), and `Bus` re-entrancy.
  Coverage 55.45% to 65.91%.
- Documentation on 37 entry-point types and a `Boardy.docc` catalog with a
  landing page and topic groups. `xcodebuild docbuild` succeeds; SwiftPM picks
  the catalog up and CocoaPods ignores it.

### Testing

- The suite no longer measures time. Nine mocks delayed their output by a literal
  second to be asynchronous while tests raced that delay against a 1–6 second
  timeout; two of them failed the 1.62.0 release on code that had already passed.
  Delays became plain `async` and every remaining timeout is one generous
  deadlock guard. Full suite: 9.75s to 0.34s.
- Three tests that asserted nothing were rewritten to assert something.

### Documentation

- Corrected the CocoaPods trunk statements. 1.61.0 has been on the trunk since
  2026-08-02; five places in this repository said it had not been published. A
  dependency without a version bound resolves it and inherits the iOS 14 floor;
  anything that must stay below that pins `~> 1.60`.

## [1.62.0] - 2026-08-02

A correctness and hygiene release. No public declaration was removed, no new
deprecation was introduced, and no release-build behavior changed for callers who
were not already hitting one of the defects below.

Verified by hosted CI on every commit: build, 73 tests, `pod lib lint`, and
public-API verification against the 1.61.0 baseline.

### Fixed

- `TaskBoard` and `ResultTaskBoard` ran their executor more than once under
  concurrent activation. Claiming the activation slot read the counter and wrote
  it back as two separate locked operations, so simultaneous callers all saw an
  idle board. Measured before the fix with 100 concurrent activations: the
  executor ran 4 times on `TaskBoard` and 5 on `ResultTaskBoard`.
- A duplicate executor completion drove `TaskBoard`'s counter below zero and left
  the board permanently reporting `isProcessing`. Releasing the slot is now
  idempotent, so the second completion is a no-op — matching the terminal-event
  behavior `BlockTaskBoard` already guaranteed.
- `Motherboard.flows` was a plain array read during flow dispatch while
  registration appended to it. Because boards deliberately send output from
  whichever executor their work finished on, that read is not a main-thread-only
  path; the storage is now locked and readers take a snapshot. No caller
  obligation is added.
- `BoardProducer` scanned its registration sets linearly on every lookup even
  though `BoardRegistration` hashes on identifier alone. Lookups are now O(1).

### Added

- `registerBoard(_:replacingExisting:factory:)` on `BoardDynamicProducer`. The two
  built-in producers disagree on duplicate registration — `BoardProducer` keeps the
  first factory, `BoardContainer` keeps the last — and always have. Both defaults
  are preserved; this states the intent explicitly and means the same thing on
  either. The protocol requirement ships with a default implementation so existing
  external conformers keep compiling.
- DEBUG diagnostics for paths that previously dropped work silently: duplicate
  board registration, activations discarded by a barrier whose owner was released,
  activations a barrier board could not interpret, and data reaching
  `ChainDataHandler` with no matching handler and no fallback.

### Changed

- The deprecation on the zero-width-space `GatewayBarrierRegistration.exempt`
  spelling now explains the invisible character. `renamed:` offered a fix-it that
  rendered identically to the problem, which made the warning unactionable.
- `ContinuousBoard` carries documentation and a once-per-process DEBUG note
  pointing at `ModernContinuableBoard`. It is deliberately **not** deprecated:
  `init(identifier:motherboard:)` accepts a caller-assembled motherboard and the
  modern type has no equivalent, so migrating changes construction rather than the
  type name.

### Removed

- Internal `Atomic` property wrapper and `SafeArray`, neither of which had a
  correct or a live use left.
- 4.7 MB of generated API artifacts from `docs/api/`. The digester graphs are now
  derived from the committed `.swiftinterface` files by `tools/derive-api-graph.sh`
  during CI, and the declaration inventory and verification report are published as
  run artifacts. One deleted graph was actively misleading: it was labelled
  authoritative while reporting two inherited constructors as removed and fourteen
  phantom type changes.
- Process documents (plan transcripts, living roadmap, governance records) from the
  shipped repository. Their durable content moved into `docs/reference/compatibility.md`,
  `SECURITY.md` and `.github/CODEOWNERS`.

## [1.61.0] - 2026-08-02

Boardy 1.61.0 is published from annotated tag `1.61.0` at the merged PR #10 commit. It remains
pre-G1: hosted CI passed on Xcode 26.4.1 / `macos-26`, but older runtimes, other devices and N-1
Xcode remain unverified; organization production support is not claimed. CocoaPods metadata and
Example lock were verified, but CocoaPods trunk publication is not claimed. The iOS 14 floor,
compatibility boundary and migration path are documented in
[`docs/migrations/1.61.md`](docs/migrations/1.61.md) and
[`docs/reference/compatibility.md`](docs/reference/compatibility.md).

No GitHub Release object was published for tag `1.61.0`. The annotated tag is the release artifact.

### Added

- An immutable Boardy 1.60.1 public-API baseline and a self-verifying compatibility check.
- API-stability, ownership, consumer-inventory, contribution, conduct, support, security and
  release-governance documentation for the 1.x line.
- Structured GitHub issue forms and a pull-request checklist for compatibility-aware intake.

### Changed

- Selected iOS 14 as the 1.61 candidate floor under the project-specific minor-version policy;
  SwiftPM metadata, a local consumer smoke package and migration documentation are prepared for
  maintainer review.
- Recorded preservation of the legacy `BlockTaskBoard` executor and complete terminal-event order
  as the approved 1.x compatibility branch.
- Deferred MainActor, framework-wide/public Sendable migration and Swift 6 language-mode readiness
  to a separate follow-up; 1.61.0 preserves caller-controlled synchronous behavior and adds no
  release main-thread precondition or queue hop. DEBUG builds assert Motherboard storage mutations
  occur on the main thread. Narrow lock-backed conformances remain audited internals.
- Documented `PluginLauncher` URL results as matched candidates and introduced the clean
  `GatewayBarrierRegistration.exempt` spelling while retaining the deprecated legacy spelling.
- Pinned template inputs to immutable revisions and removed the permission-bypassing helper script.

### Fixed

- Made attachment, array, dictionary and activation-barrier compound operations atomic, including
  reentrant insertion and failed barrier-installation cleanup.
- Corrected activation of all matching boards when optional input is absent.
- Preserved `nil` values through `CombinedFlow` and prevented handlers from running while storage is
  locked.
- Made `BlockTaskBoard` terminal delivery exactly once across success, failure, cancellation,
  cancel-before-canceler-install and late-completion paths.
- Preserved per-activation identity for `.unidentified` activation barriers so distinct application-
  scoped requests do not coalesce behind one barrier cycle.
- Added a valid popover anchor for action-sheet presentation on iPad-class presentation contexts.
- Preserved module-plugin lifetime and lazy component behavior during plugin composition.

### Security

- No vulnerability fix, security advisory or CVE is claimed for this candidate.
- Added a private vulnerability-reporting policy. Do not disclose a suspected vulnerability in a
  public issue; follow [`SECURITY.md`](SECURITY.md).

## Earlier releases

Releases before 1.61.0 did not maintain complete public release notes. Their Git tags and commit
history remain the historical record; entries are not reconstructed here without auditable source
material.
