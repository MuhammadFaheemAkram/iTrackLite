# Phase 3 — Analytics Processing Pipeline

## Phase Goal

Turn the durable queue from Phase 2 into a working **upload pipeline**. This phase adds the network seam (a protocol-based fake backend), **batching** of the pending queue, and the event **status machine** — `pending → sending → sent`, or `pending → sending → failed` (with the retry counter armed). After this phase an event's full happy-path and sad-path lifecycle exists; Phase 4 only adds *when* and *whether* to attempt (backoff + network + background).

## What Was Implemented

- **`AnalyticsService`** — the upload protocol (`upload(_:) async throws -> UploadResponse`), plus `UploadResponse` and `AnalyticsError`.
- **`FakeAnalyticsService`** — a `Sendable` fake backend that simulates latency (`Task.sleep`) and random failures (`failureRate`, clamped to `0...1`; `0` = always succeed, `1` = always fail for deterministic tests).
- **`Array.chunked(into:)`** — batching helper (100 events / 20 → five batches).
- **`UploadManager`** — an `actor` that runs one upload pass: read pending → chunk → per batch `mark(sending)` → `service.upload` → `mark(sent)` on success, or `mark(failed)` + `incrementRetry` on failure. Guards against overlapping runs with an `isUploading` flag (actor-reentrancy safe). Returns an `UploadOutcome`.
- **`TrackLiteManager.flush()`** — builds/owns the `UploadManager` and triggers an upload run.
- **Facade** — `initialize` now constructs a `FakeAnalyticsService`; `flush()` enqueues a real upload on the serial chain (so pending `track`s are persisted first).
- **Tests** — 15 new tests (42 total): batching sizes, success/failure transitions, the `sending` transition observed mid-flight, empty-queue no-op, concurrent-run coalescing, the fake service, and the chunking helper.

## SDK Concepts Demonstrated

- **Network behind a protocol** — `AnalyticsService` lets the SDK fake the backend, swap in `URLSession` later, and test without a server, all with zero caller changes.
- **Batching** — bounded request sizes so a large backlog uploads as several small requests instead of one huge one.
- **Explicit status machine** — every event has a well-defined state, persisted at each transition, so a crash mid-upload leaves a recoverable record.
- **Durability across launches** — verified live: an event tracked in a previous run was still `pending` on next launch and uploaded on flush.

## iOS / Swift Concepts Demonstrated

- **Actors & reentrancy** — `UploadManager.isUploading` set synchronously before the first `await`, so a reentrant `upload()` during a network suspension is coalesced rather than double-uploading.
- **`Sendable` final class** — `FakeAnalyticsService` conforms to `Sendable` purely via immutable stored properties (no locks).
- **`Task.sleep(for:)`** with `Duration` to simulate latency.
- **Structured concurrency in tests** — `async let` to launch two overlapping upload runs and assert coalescing.
- **Typed error flow** — `throws` / `#expect(throws:)` and `do/catch` mapping a thrown batch to a `failed` transition.

## Event Flow (this phase)

```
TrackLite.flush()
   → TrackLiteManager.flush()
   → UploadManager.upload()
        read pending  ──▶ chunk(batchSize)
        for each batch:
           repository.mark(sending)          // persisted
           AnalyticsService.upload(dtos)      // fake network
             success ─▶ repository.mark(sent)
             failure ─▶ repository.mark(failed) + incrementRetry
   → UploadOutcome { batchCount, sent, failed }
```

## Important Files Added

| Path | Purpose |
|------|---------|
| `.../Internal/AnalyticsService.swift` | Upload protocol + `UploadResponse` + `AnalyticsError`. |
| `.../Internal/FakeAnalyticsService.swift` | Latency/failure-simulating fake backend. |
| `.../Internal/Array+Chunked.swift` | Batching helper. |
| `.../Internal/UploadManager.swift` | Actor pipeline: batching + status transitions. |
| `Tests/.../Support/RecordingAnalyticsService.swift` | Deterministic recording/observing test double. |
| `Tests/.../UploadManagerTests.swift` | Batching, transitions, coalescing tests. |
| `Tests/.../FakeAnalyticsServiceTests.swift` | Fake service + `Array.chunked` tests. |

## Important Types Added

| Type | Kind | Responsibility | Why it lives in that layer |
|------|------|----------------|----------------------------|
| `AnalyticsService` | `protocol` | Upload seam. | Domain — abstracts the network so it can be faked/replaced. |
| `UploadResponse` | `struct` | Server acknowledgment. | Wire — the response half of the contract. |
| `AnalyticsError` | `enum` | Upload failure signal. | Domain — drives the `failed` transition. |
| `FakeAnalyticsService` | `final class` | Offline backend simulation. | Data — the concrete (fake) network implementation. |
| `UploadManager` | `actor` | One upload pass: batch + transition. | Application — orchestrates repository + service. |
| `UploadOutcome` | `struct` | Run result. | Application — reporting for logs/dashboard/tests. |

## Folder Structure Changes

None — new types land in the existing `Sources/TrackLite/Internal/` and `Tests/TrackLiteTests/{,, Support}` folders.

## Interview Notes

- **Why is the upload seam a protocol?** So the fake backend, a future `URLSession` implementation, and test doubles are interchangeable without touching the `UploadManager`. It's dependency inversion at the network boundary.
- **Why mark `sending` *before* the network call, and persist it?** If the app dies mid-upload, the event isn't lost or silently re-sent forever — it's recorded as `sending` (recoverable) rather than appearing to still be `pending` or already `sent`.
- **What is the `isUploading` flag actually protecting against?** Actor reentrancy: while `upload()` is suspended awaiting the network, the actor can start another queued `upload()`. Setting the flag synchronously before the first `await` makes the second run a no-op, preventing interleaved double uploads.
- **Why increment `retryCount` on failure here if retry is Phase 4?** The counter is state about the event, owned by the pipeline that observed the failure. Phase 4 only *reads* it to compute backoff; recording it belongs with the failure.
- **How do you test a random fake deterministically?** Drive `failureRate` to its `0`/`1` extremes, and use a recording double for the pipeline tests so outcomes don't depend on chance.

## Learning Checklist

- ✅ Define a network seam as a `Sendable` protocol and fake it
- ✅ Simulate latency and failures for offline testing
- ✅ Batch a queue into bounded requests
- ✅ Implement and persist an explicit status machine
- ✅ Reason about and guard actor reentrancy
- ✅ Report an operation's outcome as a value type
- □ Compute exponential backoff from `retryCount` (Phase 4)
- □ Gate uploads on network availability + run them in the background (Phase 4)

## Future Improvements

- Add a `RetryEngine` that reads `failed` events, uses `retryCount` for exponential backoff (1 → 2 → 4 → 8 min), and re-queues them when their backoff elapses (Phase 4).
- Integrate a `NetworkMonitor` so uploads are suppressed offline and drained when connectivity returns (Phase 4).
- Register a `BGTaskScheduler` processing task for periodic background flushes (Phase 4).
- Record `lastUploadDate` and surface `UploadOutcome` counts on the debug dashboard (Phase 5).
