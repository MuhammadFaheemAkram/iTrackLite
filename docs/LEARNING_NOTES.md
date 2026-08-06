# Learning Notes

A consolidated tour of the iOS/Swift and SDK-design concepts TrackLite demonstrates, gathered from all six phases. Each phase also has its own `PHASE_X_SUMMARY.md` with a focused walkthrough.

## Swift concurrency (Swift 6, strict)

- **Actors for state isolation.** `TrackLiteManager` owns the mutable SDK state (user id, connectivity, last-upload time); `UploadManager` owns the upload run. No locks, no data races.
- **`@ModelActor`.** `EventStore` binds a SwiftData `ModelContext` to an actor's executor, guaranteeing every read/write happens in one isolation domain — the reason concurrent `track` calls can't corrupt or lose data.
- **`Sendable` value types.** `TrackLiteConfig`, `TrackLiteEvent`, `StoredEvent`, and `TrackLiteStatistics` cross actor boundaries safely.
- **Actor reentrancy.** `UploadManager.isUploading` is set *before the first `await`* so a reentrant `upload()` during a network suspension is coalesced — a concrete lesson in why "actor = serialized" is not the same as "no interleaving".
- **Serial task chain.** Synchronous, non-blocking public methods preserve call order by chaining `Task`s (`await previous?.value`).
- **Structured concurrency.** `withTaskGroup` (stress tests), `async let` (overlapping runs), `Task` lifetimes, and `[weak self]` in a long-lived monitor task.
- **`AsyncStream`.** Connectivity is modeled as a stream of `Bool`, bridged from `NWPathMonitor` with `onTermination` cleanup.

## SwiftData

- `@Model`, `@Attribute(.unique)`, a dedicated `ModelContainer` + `ModelConfiguration` (on-disk and in-memory).
- Querying with `FetchDescriptor`, `#Predicate`, `SortDescriptor`, `fetchCount`, and batch `delete(model:)`.
- Storing an enum as a raw `String` for predicate-friendliness; lightweight schema evolution (adding `lastAttemptAt`).

## Architecture & SDK design

- **Layering:** public API → application (actors) → domain (protocols) → data (concrete).
- **Three representations** of an event (domain / persistence / wire) bridged only by mappers — each changes for its own reasons.
- **Dependency inversion:** the manager/pipeline depend on `EventRepository`, `AnalyticsService`, `NetworkMonitor` protocols; production and tests supply different conformances.
- **Durable-first pipeline:** persist before uploading, so nothing is lost across crashes/offline.
- **Minimal public surface:** internals were rebuilt across five phases without the public API changing shape.
- **Scoped debug surface:** `TrackLite.Debug` keeps demo controls out of the everyday API.

## Networking & reliability patterns

- **Batching** a queue into bounded requests (`Array.chunked`).
- **Explicit status machine** persisted at each transition.
- **Exponential backoff** with a dead-letter cutoff, driven by persisted `retryCount` + `lastAttemptAt` (survives restarts).
- **Connectivity gating:** suppress uploads offline, drain on reconnect — independent of retry timing.
- **Background execution:** `BGTaskScheduler` / `BGProcessingTaskRequest`, guarded with `#if os(iOS)` so the package stays cross-platform.

## SwiftUI & app patterns

- `@Observable` view model + `@State`; a cancellable `.task` polling loop feeding the UI.
- Hand-built `Binding(get:set:)` routing `Toggle`/`Slider` into SDK calls.
- `NavigationStack`, `LazyVGrid`, `ToolbarItem`, `contentTransition(.numericText())`, `.percent` formatting.

## Tooling & project mechanics

- Local **Swift Package** (library + test target), Swift 6 language mode.
- **Swift Testing**: `@Test`, `#expect`, `#require`, `@Suite`, async tests, protocol fakes.
- Xcode **file-system synchronized groups**; merging a partial `Info.plist` with generated keys; a `PBXFileSystemSynchronizedBuildFileExceptionSet` to keep the plist out of Copy Resources.
- **`@preconcurrency import`** to adopt a not-yet-`Sendable` system framework under Swift 6.
- GitHub Actions CI on a macOS runner.

## The single biggest idea

> **Treat the network as best-effort on top of a durable local queue.** Everything else — batching, retry, offline handling, background upload — is a policy layered over "the event is already safely on disk." That inversion is what makes "no event is lost" achievable.
