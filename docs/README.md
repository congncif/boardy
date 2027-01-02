# Boardy documentation

Boardy is a Swift framework for coordinating workflows across iOS modules. This portal groups the public documentation by the question it answers.

## Start here

- [Cài Boardy 2.0.0 bằng SwiftPM](getting-started/installation.md#swift-package-manager) · [CocoaPods qua Git tag hoặc podspec JSON](getting-started/installation.md#cocoapods)
- [Tạo app và chạy UI test](getting-started/bootstrap.md) · [Thêm Board và module](getting-started/workflow.md) · [Từ điển tools](reference/tools.md)
- [Chọn đích khi đóng context](getting-started/workflow.md#quay-về-context-trước-hoặc-giữ-lại-màn-nguồn) · [Cập nhật template cũ](reference/templates.md#cập-nhật-board-đã-sinh) · [Kiểm tra snapshot trên iPad](getting-started/dismissal-sample.md)
- [README](../README.md) for the product overview and quick start.
- [Introducing Boardy](getting-started/introducing-boardy.md) for the core design.
- [Adding a feature](getting-started/adding-a-feature.md) for a new Board and module.
- [Modules and plugins](getting-started/modules-and-plugins.md) for application assembly.

## Public documentation

### Getting started

See the [getting started index](getting-started/README.md).

- [Introducing Boardy](getting-started/introducing-boardy.md)
- [Adding a feature](getting-started/adding-a-feature.md)
- [Modules and plugins](getting-started/modules-and-plugins.md)
- [Cấu hình khởi động có kiểu với MainOptionKey](getting-started/modules-and-plugins.md#mainoptionkey)
- [Opening deep links](getting-started/deep-links.md)

### Guides

See the [guides index](guides/README.md).

- [Flows and board lifetime](guides/flows-and-lifetime.md)
- [ComponentKit](guides/component-kit.md)
- [BoardPort access](guides/board-port.md)
- [Nối BoardPort với UIComposable 2.0](guides/uicomposable.md)
- [Case study Dashboard và routing boundary](guides/board-port.md#case-study-dashboard)
- [Activation and gateway barriers](guides/activation-barriers.md)
- [Usage guide in Vietnamese](guides/usage-guide-vi.md)
- [Feature case studies](guides/examples/login-port.md)

### Reference

See the [reference index](reference/README.md).

- [Boardy 2.0 runtime contract](reference/runtime-contract.md)
- [Compatibility](reference/compatibility.md)
- [Testing](reference/testing.md)
- [Sổ lệnh sinh file cho agent](reference/tools.md#sổ-lệnh-sinh-file-cho-agent) · [Template Xcode và CLI](reference/templates.md)
- [BoardPort lint rules](reference/lint.md)
- [Type-safety audit](reference/type-safety-audit.md)
- [1.x API stability policy](reference/api-stability-1x.md)
- [API baselines](api/BASELINE_PROVENANCE.md)

### Migrations

See the [migration index](migrations/README.md).

- [Migrate to 1.61](migrations/1.61.md)
- [Migrate from 1.x to 2.0](migrations/2.0.md)

### Architecture

See the [architecture index](architecture/README.md).

- [RFC 002 · Type checking at the BoardPort boundary](architecture/rfcs/002-type-safe-ports.md)
- [RFC 003 · Typed Board contracts](architecture/rfcs/003-typed-board.md)
- [ADR 0001 · Deferred actor isolation](architecture/adr/0001-boardy-1x-main-actor.md)

## Contributor entry points

- [Contributing](../CONTRIBUTING.md)
- [Security policy](../SECURITY.md)
- [Support](../SUPPORT.md)
- [Release procedures](../RELEASING.md)
- [Changelog](../CHANGELOG.md)
