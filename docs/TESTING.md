# Testing

TrackLite is tested with **Swift Testing** (`@Test`, `#expect`, `#require`, `@Suite`). As of the final phase there are **66 tests across 16 suites**, all passing.

## Running the tests

```bash
cd Packages/TrackLite
swift test
```

Or run the **TrackLite** package scheme in Xcode. The SDK also builds and tests on macOS (the package declares `.macOS(.v14)`), so the suite runs from the command line with no simulator.

## Philosophy

- **Test through protocols.** The manager and pipeline depend on `EventRepository`, `AnalyticsService`, and `NetworkMonitor`, so tests inject in-memory fakes (`FakeEventRepository`, `RecordingAnalyticsService`, `FakeNetworkMonitor`) or a real in-memory `EventStore`.
- **SwiftData in-memory.** Storage tests use `ModelContainer.trackLite(inMemory: true)` — real SwiftData behavior, nothing written to disk.
- **Deterministic, not timing-dependent.** Randomness (fake failures) is driven to its `0`/`1` extremes; time-based retry is tested by controlling `lastAttemptAt` rather than sleeping.

## What's covered

| Suite(s) | Area | Highlights |
|----------|------|-----------|
| Public models · Facade smoke | Public API | Config defaults (incl. `maxRetryCount`), event fields, status raw values; the whole public surface is callable. |
| Event mapping | Mappers | domain ↔ persistence ↔ wire round-trips; JSON payload encode/decode incl. corrupt-data tolerance. |
| EventStore (SwiftData) | Storage | save/pending/mark/retry/counts/deleteAll; predicate filtering; fetch limits; empty-id no-ops. |
| TrackLiteManager | Identity + persistence | user id attachment, clear, multi-track, flush drains. |
| Actor queue concurrency | Concurrency | **200 concurrent `track` calls → exactly 200 unique persisted events** (no loss/dupes). |
| UploadManager pipeline | Upload | batching (100→5×20, remainder), sent/failed transitions, `sending` observed mid-flight, empty no-op, **concurrent-run coalescing**. |
| FakeAnalyticsService · Array.chunked | Fake backend + helper | failure-rate extremes + clamping; chunking edge cases. |
| BackoffPolicy | Retry timing | 1/2/4/8-min schedule, overflow cap, max cutoff, due-ness. |
| Retry engine | Retry behavior | due→retried, fresh→skipped, exhausted→stays failed, re-fail→`retryCount` grows, `markFailed` bookkeeping. |
| Network monitor integration | Connectivity | stream yields, **offline suppresses upload**, **reconnect drains** the queue. |
| Statistics + connectivity override + failure control | Phase 5 features | stats math, manager snapshot, `lastUploadAt` set vs nil, override suppress/drain, settable failure rate. |

## Notable techniques

- **`withTaskGroup`** to hammer the actor queue from hundreds of tasks and assert consistency.
- **Mid-flight observation** — a recording fake peeks at the store during `upload()` to prove the `pending → sending` transition is persisted before the network call.
- **Reentrancy test** — two `async let` upload runs with an injected delay confirm the `isUploading` guard coalesces overlapping runs.
- **`#require`** to unwrap-or-fail snapshots before asserting.

## Test doubles

| Double | Conforms to | Purpose |
|--------|-------------|---------|
| `FakeEventRepository` | `EventRepository` | In-memory store for manager logic tests. |
| `RecordingAnalyticsService` | `AnalyticsService` | Records batches, forces success/failure, optional delay + store peek. |
| `FakeNetworkMonitor` | `NetworkMonitor` | Push connectivity changes into the stream. |

## CI

`.github/workflows/ios-ci.yml` runs on every push/PR to `main`: it builds and tests the package (`swift build` + `swift test`) and builds the sample app with `xcodebuild` on a simulator destination.
