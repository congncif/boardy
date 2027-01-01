# Releasing Boardy 2.0.0

Review the [major version contract](docs/reference/runtime-contract.md). Verify both podspecs, both SwiftPM products and the 2.0.0 baseline. After release approval, publish Boardy before BoardyLegacy because the adapter requires the exact core version. A version declaration alone does not establish publication.

## Kiểm tra Boardy 2.0.0

- Dùng Xcode 27 trở lên và Swift 6.4. Kiểm tra các manifest, podspec và module sinh từ template v2 cùng đặt iOS 15.
- Chạy [các gate cục bộ](docs/reference/testing.md) và đối chiếu [workflow CI](.github/workflows/ci.yml) trên đúng SHA ứng viên. Ba job swiftpm, cocoapods và api-verify đều phải thành công. Kiểm tra báo cáo API và inventory trong artifact.
- SwiftPM build thêm client trong Examples/SwiftPMSmoke bằng Swift 6 language mode. Thư viện dùng Swift 5 language mode để bảo toàn hợp đồng executor của callback. Việc build trên SDK mới chỉ xác minh deployment target, chưa kiểm chứng runtime iOS 15.
- Đối chiếu [Git tag UIComposable](docs/reference/compatibility.md#uicomposable-2x) trong Podfile của Example và Starter với `Example/Podfile.lock` và revision trong bốn file `Package.resolved`. Chạy test plugin, `ComposableTests` trên cả hai kênh và [lint với checkout SwiftPM](docs/reference/testing.md#cocoapods).
- Khi phát hành, dùng cùng tag cho hai podspec và kiểm tra lại kết quả resolve từ tag trên checkout sạch.

## Historical 1.x release procedure

This document is the maintainer checklist for Boardy 1.x. It separates candidate preparation,
the requester-authorized pre-G1 GitHub release, later production-support designation and CocoaPods
publication because each has a different gate and authority.

Boardy 1.61.0 is published from annotated tag `1.61.0` after PR #10 merged into `master`. Hosted CI
passed on `macos-26` with Xcode 26.4.1, so this release has hosted evidence but remains pre-G1:
older runtimes/devices, N-1 Xcode and organization production support remain unclaimed. The owner is
recorded in [`.github/CODEOWNERS`](.github/CODEOWNERS) and the private security contact in
[`SECURITY.md`](SECURITY.md).
`1.61.0` and `1.63.0` are published to the CocoaPods trunk; `1.62.0` was skipped, and `1.63.1` ships
no code change so it stands as a tag only. Trunk publication is a separate step from tagging and
needs its own authority — see
[`SUPPORT.md`](SUPPORT.md#version-status).

## Versioning policy

Boardy uses a project-specific 1.x policy rather than claiming strict Semantic Versioning:

- A minimum-platform increase may ship in a minor release when its consumer impact and migration
  path are documented. Boardy 1.61.0 therefore raises the floor from iOS 12 to iOS 14.
- Major versions are reserved for a separately approved big update.
- Removing or renaming a public declaration, making it less visible, tightening generic or
  `Sendable` constraints, changing synchronous/throwing semantics, or adding a global actor to an
  existing declaration still requires a separately approved major-update plan.
- Observable executor, ordering, callback and main-thread behavior is part of the compatibility
  contract even when it is absent from a Swift signature.
- Deprecation is not removal permission. A deprecated 1.x declaration remains available through the
  documented major migration window.

See [`docs/reference/api-stability-1x.md`](docs/reference/api-stability-1x.md) for the normative contract.

## 1. Confirm authority and gates

Before creating a future Boardy release tag or GitHub Release:

- [ ] `CODEOWNERS` contains the confirmed owner handle, who is also the release actor.
- [ ] A private security reporting contact/channel exists in `SECURITY.md`.
- [ ] The compatibility matrix and consumer dispositions are owner-approved.
- [ ] Release notes explicitly state that hosted CI/G1, older-runtime/device evidence and
      organization production support are deferred.
- [ ] The final joined consistency review and its single corrective batch are complete.
- [ ] The release actor has explicit authority for commit, push, annotated tag and GitHub Release.
- [ ] Any CocoaPods publication, if planned later, has separate explicit authority.

If any item is missing, continue candidate work but do not create the GitHub release. Hosted CI is
required before a later G1/organization-production-support claim, not before this explicitly
authorized GitHub-only release.

## 2. Set the release contract

For 1.61.0, confirm all normative locations agree:

- [ ] `Boardy.podspec` has version `1.61.0`, Swift `5.0` and iOS `14.0`.
- [ ] `Package.swift` uses Swift tools 5.9, iOS 14 and the `Boardy` umbrella product.
- [ ] SwiftPM resolves `UIComposableCore` from the exact public UIComposable `1.1.0` tag.
- [ ] The Example Podfile/project and generated Pods use iOS 14.
- [ ] `README.md`, `CHANGELOG.md`, `docs/reference/compatibility.md` and
      `docs/migrations/1.61.md` exist and describe the same version, platform and toolchain.
- [ ] Add the release date to the changelog when the version is published.

Do not add a branch dependency or move an existing public tag to make resolution pass.

## 3. Resolve dependencies reproducibly

Use Xcode 26.4.1 explicitly and keep project-scoped state under the ignored `.build-local`
directory on the repository drive:

```sh
xcode-select -p
xcodebuild -version
mkdir -p .build-local/DerivedData
mkdir -p .build-local/SourcePackages
mkdir -p .build-local/Results
pod update UIComposable --project-directory=Example
pod install --project-directory=Example
xcodebuild -resolvePackageDependencies \
  -scheme Boardy \
  -clonedSourcePackagesDirPath .build-local/SourcePackages \
  -disablePackageRepositoryCache
```

The version output must be `Xcode 26.4.1`. Do not use an empty custom `-packageCachePath` with this
toolchain. Record the resolved UIComposable versions and verify that no mutable branch or local path
remains in the release manifest or lock state.

## 4. Run the local candidate matrix

Every executable test in the current execution must target only iPhone 17 / iOS 26.4. Use unique
DerivedData and result paths under `.build-local`, disable parallel simulator destinations and do not
start another runtime or device.

Run these rows with `-clonedSourcePackagesDirPath .build-local/SourcePackages` and
`-disablePackageRepositoryCache`:

1. SwiftPM `Boardy` tests in Swift 5 language mode.
2. Generic iOS Simulator build with `IPHONEOS_DEPLOYMENT_TARGET=14.0` and Swift 5 language mode.
3. `Examples/SwiftPMSmoke` generic consumer build in Swift 5 language mode.
4. UIComposable 1.1.0 package tests in its already-validated modes.

Boardy Swift 6 language mode, MainActor isolation and Sendable migration are not 1.61.0 release
gates. They belong to the separately approved follow-up plan and must not be simulated with unsafe
annotations or warning suppression.

For the original SPM-first candidate procedure, CocoaPods tests and `pod lib lint` were deferred;
Boardy 1.61.0 later passed the hosted CocoaPods test/lint row on exact merge SHA
`eba3b311b28066c604dd878f92df799d99ed06f0`. Always finish with
`git diff --check` and `git status --short`.

Retain Xcode version, destination, logs and result bundles under `.build-local/Results`. Local results
are evidence for the candidate only; older-runtime/device, N-1 Xcode and hosted results must not be
inferred from them.

## 4b. Version metadata

- [ ] Bump `s.version` in `Boardy.podspec`.
- [ ] Run `pod install --project-directory=Example` and commit `Example/Podfile.lock`.
      CI installs with `--deployment`, which treats a stale lock as an error. Neither
      `pod lib lint` nor `xcodebuild test` reads the lock, so local verification will not
      catch this — only `pod install --deployment` will.

## 5. Verify public API and documentation

- [ ] Confirm the `api-verify` job passed on the release commit. It builds with library evolution,
      derives both graphs from `.swiftinterface`, runs `tools/verify-public-api.sh` against the
      active baseline and renders the declaration inventory. Its report, inventory and candidate
      interface are downloadable run artifacts.
- [ ] Confirm the report shows zero removed/renamed declarations and no global-actor annotation
      added to an existing declaration.
- [ ] Commit the run's candidate `.swiftinterface` as `docs/api/Boardy-<version>.swiftinterface`
      and promote it to the active baseline in `.github/workflows/ci.yml`,
      `docs/api/BASELINE_PROVENANCE.md` and `docs/reference/api-stability-1x.md`. The baseline must always be
      the latest released line: a declaration absent from the baseline cannot be reported as
      removed, so an older baseline would silently permit deleting what the newer release added.
- [ ] Confirm migration guidance covers the iOS floor, unchanged caller-controlled execution,
      DEBUG-only Motherboard main-thread assertions with no release queue hop/precondition,
      `BlockTaskBoard` executor/order, `GatewayBarrierRegistration.exempt`, URL matching and
      CocoaPods-to-SwiftPM migration.
- [ ] Confirm no document describes the typed façade over `Any?` as end-to-end typed transport.

Any source, package dependency or public-declaration correction invalidates the corresponding API
capture. Recapture and rerun the affected verification before selecting the release SHA.

## 6. Select and review the candidate SHA

- [ ] Commit complete semantic changes and push the candidate branch using the separately granted
      Git authority.
- [ ] Confirm the working tree is clean, including untracked files.
- [ ] Record the exact candidate SHA.
- [ ] Run the one final independent consistency review over the complete branch diff.
- [ ] Apply accepted in-scope P0/P1 findings in one corrective batch and rerun only affected
      executable/API checks.
- [ ] Record the final reviewed SHA and verify the local matrix/review ran against that exact SHA.

Do not tag an earlier green commit after a corrective change. Local logs support only this
pre-G1 GitHub release and do not replace future hosted final-SHA evidence.

## 7. Finalize changelog and create the GitHub release

Finalize changelog/release metadata before each release's joined consistency review. After that
review and its corrective batch, tracked files must remain unchanged. For the already published
1.61.0 tag, use Task 14's recorded evidence; only after all future GitHub-release gates pass:

1. Confirm the joined review included the actual 1.61.0 release date and final release metadata.
2. Verify release notes prominently disclose the iOS 14 floor, migration guide, compatibility
   evidence boundary, executor contract and absence of CocoaPods publication.
3. Verify the branch is clean and HEAD equals the final reviewed SHA.
4. Create an annotated tag at the reviewed release SHA and verify it locally. Cryptographic signing
   is deferred with `OSS-005`/`OSS-006`; do not describe this tag as signed:

   ```sh
   git tag -a 1.61.0 <reviewed-release-sha> -m 'Boardy 1.61.0'
   test "$(git cat-file -t refs/tags/1.61.0)" = tag
   test "$(git rev-parse 'refs/tags/1.61.0^{}')" = "<reviewed-release-sha>"
   ```

5. Push the tag without force, verify the remote peeled tag equals the reviewed SHA, then create the
   GitHub Release from that exact tag.
6. Verify the public release URL and attached release notes explicitly say hosted CI/G1 and
   CocoaPods publication are deferred. Never move or replace a published tag.

If an existing tag points elsewhere, stop. Do not use a lightweight tag, force-push or silently
create a release from another SHA.

## 8. CocoaPods transition checklist

Trunk publication is a separate step from tagging, with its own authority. `1.61.0` and `1.63.0` are
on the trunk; `1.62.0` was skipped and `1.63.1` carries no shipped-code change. Tagging a version
does not publish it, and a tag must never be moved or replaced to make a publication succeed.

A skipped version is fine — trunk history need not be contiguous — but the changelog must let a pod
consumer see what they are jumping over.

For each publication:

- [ ] Confirm UIComposable dependency availability and the exact Boardy pod constraint.
- [ ] Re-read [`SUPPORT.md`](SUPPORT.md#version-status) and confirm the
      recorded consumer disposition still holds for the floor this release carries.
- [ ] Re-resolve the Example lock, rerun the CocoaPods test row and pass `pod lib lint` from a clean
      tagged checkout.
- [ ] Confirm the podspec source tag is the annotated public tag for the version being published and
      its peeled SHA matches the reviewed release commit.
- [ ] Obtain explicit CocoaPods publication authority and record the release actor.
- [ ] Publish through the approved CocoaPods process, then verify the public podspec and install it
      in a disposable consumer.

A GitHub Release does not imply a CocoaPods release, and successful pod lint does not authorize
publication.

## 9. Post-release verification

- [ ] Verify local and remote annotated tag objects peel to the reviewed SHA.
- [ ] Verify the GitHub Release is public and its notes match the changelog, **or** record that the
      annotated tag is the only release artifact. `1.61.0` shipped without a Release object; that is
      a valid outcome, not an open item, as long as the changelog says so.
- [ ] Resolve SwiftPM by exact version from a clean external consumer.
- [ ] Record any deferred CocoaPods publication and hosted compatibility follow-up without rewriting
      the released evidence.
- [ ] If rollback is required, publish a new corrective version; never move the existing tag.
