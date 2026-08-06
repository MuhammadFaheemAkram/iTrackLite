# Phase 4 — Retry + Background Upload

## Phase Goal

Make the pipeline **resilient and autonomous**. Phase 3 could upload once, on demand; this phase decides *whether* and *when* to attempt: retry failed events on an exponential backoff, suppress uploads while offline and drain them on reconnect, and run periodic uploads in the background via `BGTaskScheduler`. After this phase the "no event is lost" promise holds across failures, flaky networks, and app backgrounding.

## What Was Implemented

- **`BackoffPolicy`** — a pure value type computing the retry schedule (1 → 1 min, 2 → 2 min, 3 → 4 min, 4 → 8 min …, capped), a `shouldRetry` cutoff at `maxRetryCount`, and an `isDue` check from `lastAttemptAt`.
- **`lastAttemptAt`** added to `EventEntity`/`StoredEvent` (+ mapper); a new `markFailed(_:attemptedAt:)` repository op that atomically sets `failed`, increments `retryCount`, and stamps the attempt time; plus `failedEvents()` for the retry scan.
- **Retry requeue in `UploadManager`** — each run first moves due `failed` events back to `pending` (skipping those past `maxRetryCount`, which become durable dead-letters), then uploads.
- **`NetworkMonitor`** — protocol (`var isOnline: AsyncStream<Bool>`) + `NWPathNetworkMonitor` (real, `NWPathMonitor`). The manager consumes the stream, suppresses `flush()` while offline, and **drains the queue on the offline→online transition**.
- **`BackgroundUploadScheduler`** (iOS-only) — registers a `BGProcessingTask`, runs a flush, and reschedules ~every `flushInterval`. Exposed as `TrackLite.registerBackgroundUploads()`.
- **Config** — added `maxRetryCount` (default 5) to `TrackLiteConfig`.
- **Sample app** — registers background uploads at launch; added `Info.plist` with `BGTaskSchedulerPermittedIdentifiers` + `UIBackgroundModes` (merged with the generated plist; excluded from Copy Resources via a synchronized-group exception).
- **Tests** — 16 new tests (58 total): backoff schedule/cutoff/overflow/due-ness, retry requeue (due / not-yet / exhausted / re-fail), and network integration (stream yields, offline suppression, reconnect drain).

## SDK Concepts Demonstrated

- **Exponential backoff with a dead-letter cutoff** — failures don't hammer the server or retry forever.
- **Durable retry state** — `retryCount` + `lastAttemptAt` live on the persisted record, so backoff survives app restarts.
- **Connectivity-aware uploading** — offline is a first-class state: keep persisting, stop attempting, resume on reconnect.
- **Background execution** — the SDK keeps working when the app isn't foregrounded, on the OS's schedule.

## iOS / Swift Concepts Demonstrated

- **`AsyncStream`** as a connectivity event source, consumed in a long-lived `Task` inside an actor (`[weak self]` to avoid a retain cycle).
- **`Network.NWPathMonitor`** bridged into structured concurrency via `AsyncStream` + `onTermination` cleanup.
- **`BGTaskScheduler` / `BGProcessingTaskRequest`**, guarded with `#if os(iOS)` so the package still builds/tests on macOS.
- **`@preconcurrency import`** to adopt a not-yet-`Sendable` system framework under Swift 6.
- **`Duration` arithmetic** (`*`, a `timeInterval` bridge) for backoff math.
- **Xcode project mechanics** — merging a partial `Info.plist` with generated keys, and a `PBXFileSystemSynchronizedBuildFileExceptionSet` to keep it out of Copy Resources.

## Event Flow (this phase)

```
Upload run (flush / reconnect / background task)
   guard isOnline                         // offline → suppressed, events stay pending
   requeue due failures:                  // failed → pending when now ≥ lastAttemptAt + backoff(retryCount)
        skip if retryCount ≥ maxRetryCount // dead-letter
   upload pending in batches              // pending → sending → sent
        on failure → markFailed           // sending → failed, retryCount++, lastAttemptAt = now

Connectivity: monitor.isOnline (AsyncStream) → manager.setOnline(_:)
   offline→online ⇒ flush() (drain)

Background: BGTaskScheduler → runScheduledFlush() → flush(); reschedule(+flushInterval)
```

## Important Files Added

| Path | Purpose |
|------|---------|
| `.../Internal/BackoffPolicy.swift` | Exponential-backoff schedule + due-ness + `Duration.timeInterval`. |
| `.../Internal/NetworkMonitor.swift` | Connectivity protocol + `NWPathMonitor` implementation. |
| `.../Internal/BackgroundUploadScheduler.swift` | iOS `BGTaskScheduler` registration/scheduling. |
| `SampleApp/Info.plist` | Background task identifier + processing mode. |
| `Tests/.../Support/FakeNetworkMonitor.swift` | Controllable connectivity stream for tests. |
| `Tests/.../BackoffPolicyTests.swift` | Backoff schedule/cutoff/overflow/due tests. |
| `Tests/.../RetryTests.swift` | Retry requeue behavior tests. |
| `Tests/.../NetworkMonitorTests.swift` | Offline-suppress / reconnect-drain / stream tests. |

## Important Types Added

| Type | Kind | Responsibility | Why it lives in that layer |
|------|------|----------------|----------------------------|
| `BackoffPolicy` | `struct` | Retry timing + cutoff, pure. | Domain — testable policy, no side effects. |
| `NetworkMonitor` | `protocol` | Connectivity source. | Domain — abstracts `NWPathMonitor` for faking. |
| `NWPathNetworkMonitor` | `final class` | Real connectivity via `NWPathMonitor`. | Data — the concrete system integration. |
| `BackgroundUploadScheduler` | `enum` (iOS) | `BGTaskScheduler` wrapper. | Platform — OS scheduling seam. |

## Folder Structure Changes

None — new SDK types land in `Sources/TrackLite/Internal/`, test doubles in `Tests/TrackLiteTests/Support/`.

## Interview Notes

- **How does the backoff know when to retry?** Each failure stamps `lastAttemptAt` and bumps `retryCount`; a retry is due when `now ≥ lastAttemptAt + base·2^(retryCount-1)`. Because that state is persisted, backoff is correct even across app launches.
- **What happens after `maxRetryCount`?** The event stops being requeued and remains a durable `failed` record — a dead letter — rather than being dropped or retried forever.
- **Why gate on connectivity instead of just letting uploads fail offline?** Failing offline would burn retries and backoff on a condition we can detect. Suppressing while offline and draining on reconnect preserves the retry budget for real server failures.
- **Why is `BGTaskScheduler` code behind `#if os(iOS)`?** `BackgroundTasks` isn't available on plain macOS; guarding it keeps the package building and unit-testable on the Mac while the real scheduling ships to iOS hosts.
- **Why `@preconcurrency import BackgroundTasks`?** Its callback types predate `Sendable`; the annotation lets the SDK adopt them under Swift 6 strict concurrency without unsafe escapes.
- **How is retry tested deterministically despite involving time?** The tests control `lastAttemptAt` (e.g. "one hour ago" vs "now") and let the policy compare against the real clock, so due/not-due is decided by data, not by waiting.

## Learning Checklist

- ✅ Implement exponential backoff as a pure, testable policy
- ✅ Persist retry state so it survives restarts
- ✅ Dead-letter events past a retry cap
- ✅ Model connectivity as an `AsyncStream` and react to transitions
- ✅ Bridge `NWPathMonitor` into async/await
- ✅ Register and reschedule a `BGTaskScheduler` background task
- ✅ Keep an iOS-only dependency from breaking a cross-platform package
- ✅ Merge custom Info.plist keys with generated ones in a synchronized-folder project
- □ Surface live counts, last-upload time, and demo toggles on the dashboard (Phase 5)

## Future Improvements

- Surface `retryCount`, `failed` counts, and `lastUploadDate` on the debug dashboard; add demo toggles for the fake network state and failure rate (Phase 5).
- Consider jitter on the backoff to avoid thundering-herd retries across many events.
- Add a foreground periodic timer as a complement to background scheduling for long-lived sessions.
