# Event Pipeline

How an event travels from `track()` to `sent`, and every state it can occupy.

## The status machine

```
        track()                     upload batch
   ─────────────▶  pending  ──────────────────────▶  sending
                     ▲                                   │
      retry requeue  │                    success ┌──────┴──────┐ failure
      (backoff       │                            ▼             ▼
       elapsed)      └────────────  failed  ◀──  (sent)      failed
                                    (retryCount++, lastAttemptAt = now)
```

- **pending** — persisted, waiting to upload.
- **sending** — claimed by an upload run and persisted as such *before* the network call, so a crash mid-flight is recoverable.
- **sent** — the (fake) server accepted the batch. The record stays in the store (it counts toward "total tracked").
- **failed** — the batch upload threw. `retryCount` is incremented and `lastAttemptAt` stamped. The event waits for its backoff to elapse, then is requeued to `pending`.

## Ingest: `track()`

1. The facade captures a timestamp and enqueues onto the serial chain.
2. `TrackLiteManager.track` builds a `TrackLiteEvent` with the **current user id**.
3. `EventRepository.save` maps it to an `EventEntity` and inserts it as `pending`.
4. `EventStore` (`@ModelActor`) does the SwiftData insert/save on its own isolation domain.

Persistence happens **before** anything else, so an event is durable the moment `track` is processed — even if the app is killed a millisecond later.

## Drain: `flush()` / reconnect / background task

All three funnel into `TrackLiteManager.flush()` → `UploadManager.upload()`:

```
guard effectiveOnline           // offline → skip, events stay pending
requeue due failures            // failed → pending when backoff elapsed
read pending (oldest first)
chunk into batches of batchSize
for each batch:
    mark(sending)               // persisted
    AnalyticsService.upload(dtos)
      success → mark(sent)
      failure → markFailed (retryCount++, lastAttemptAt = now)
```

### Batching

The pending queue is split into batches of `batchSize` (default 20) via `Array.chunked(into:)`. 100 pending events become five requests of 20; a remainder forms a final, smaller batch. Batching bounds request size and lets partial progress persist (early batches are `sent` even if a later one fails).

### Ordering

Pending events are fetched oldest-first (`SortDescriptor(\.timestamp)`), so uploads roughly preserve tracking order.

### Overlap protection

`UploadManager` is an actor with an `isUploading` flag set **synchronously before the first `await`**. If a second run starts (e.g. a manual `flush()` during a background run) while the first is suspended on the network, the second sees the flag and coalesces to a no-op — no event is uploaded twice. This is the concrete defense against **actor reentrancy**.

## The fake backend

`FakeAnalyticsService` (an `actor`) simulates a real server:

- `Task.sleep(for: latency)` for round-trip delay.
- Throws `AnalyticsError.serverUnavailable` with probability `failureRate` (`0` never, `1` always — deterministic at the extremes for tests and demos).
- `setFailureRate(_:)` lets the debug dashboard change behavior at runtime.

Because it conforms to `AnalyticsService`, a real `URLSession`-backed implementation could replace it with **zero changes** to the pipeline.

## Observability

`UploadManager.upload()` returns an `UploadOutcome { batchCount, sent, failed, skipped }`. The manager stamps `lastUploadAt` whenever a run actually attempts a batch, and `statistics()` exposes the live per-status counts the dashboard renders.
