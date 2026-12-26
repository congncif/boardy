# Contributing to Boardy 2.0

Read [AGENTS.md](AGENTS.md), the [documentation portal](docs/README.md) and the [2.0 contract](docs/reference/runtime-contract.md). Search existing issues and pull requests first. Follow [SECURITY.md](SECURITY.md) for vulnerability reports.

## Scope

Process plans and agent workspace documents live in the separate [Boardy development repository](https://github.com/congncif/boardy-develop). Keep consumer-facing guidance, accepted architecture records and release information in this repository.

Discuss and link a reviewed ADR or RFC before changing architecture, public APIs, observable behavior, dependency direction, platform support, executor behavior, deprecations or release policy. For internal fixes that preserve the contract, explain the cause and add regression coverage.

## Local checks

Use SwiftPM through Xcode and an iPhone 17 simulator. See [test conventions and the CocoaPods check](docs/reference/testing.md). Run from the repository root. Substitute the focused test for your change.

```bash
xcodebuild test -scheme Boardy-Package IPHONEOS_DEPLOYMENT_TARGET=15.0 \
  -destination 'platform=iOS Simulator,name=iPhone 17' \
  -only-testing:BoardyTests/PortTypeSafetyTests/testActivationAndCommandReachDistinctOutputAndActionChannels
bash tools/verify-boardy-v2.sh
git diff --check
```

- For orchestration, activation, shared state and plugin initialization, reproduce the failure before fixing it. Controller and UI wiring can use test-after. Validate declarations and configuration through an appropriate build.
- Use deterministic synchronization. Avoid arbitrary sleeps and callbacks while holding locks. Preserve exactly-once termination and [BlockTaskBoard executor behavior](docs/reference/compatibility.md).
- For template changes run `python3 tools/verify-templates.py`. Compare public API changes with the [2.0.0 baseline](docs/api/BASELINE_PROVENANCE.md) and check BoardyLegacy separately. Verify affected SwiftPM and CocoaPods integrations.
- Apply the [1.x policy](docs/reference/api-stability-1x.md) on maintenance branches.

## Pull request checklist

- [ ] Each commit addresses one outcome. Exclude local data, credentials and unrelated formatting.
- [ ] Describe consumer impact, behavior and compatibility. Link design decisions when applicable.
- [ ] Report commands, toolchain, simulator, test counts, warnings and coverage gaps.
- [ ] Update the [feature index](docs/README.md), migration guide and changelog for consumer-facing changes.

Verification does not grant release authority. See [release procedures](RELEASING.md).
