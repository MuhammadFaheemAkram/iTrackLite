# Retry Strategy

Failed uploads are retried on an **exponential backoff**, bounded by a maximum attempt count, with the timing decided by persisted per-event state so it survives app restarts.

## The schedule

`BackoffPolicy` (a pure value type) computes the delay from the number of failed attempts so far (`retryCount`):

| retryCount | Delay before next attempt |
|-----------:|---------------------------|
| 1 | 1 min  (`base · 2⁰`) |
| 2 | 2 min  (`base · 2¹`) |
| 3 | 4 min  (`base · 2²`) |
| 4 | 8 min  (`base · 2³`) |
| … | doubling, exponent capped to avoid overflow |

`base` defaults to 60 s. The formula:

```swift
func delay(forRetryCount retryCount: Int) -> Duration {
    guard retryCount > 0 else { return .zero }
    let exponent = min(retryCount - 1, 16)      // cap: never overflow
    return base * Double(1 << exponent)
}
```

## When is a failed event due?

A failed event carries two persisted fields, set atomically by `markFailed(_:attemptedAt:)`:

- `retryCount` — how many times it has failed.
- `lastAttemptAt` — when it last failed.

It is due for another attempt when the backoff has elapsed **and** it still has retries left:

```swift
func isDue(retryCount: Int, lastAttemptAt: Date?, now: Date) -> Bool {
    guard shouldRetry(retryCount: retryCount) else { return false }   // under the cap
    let last = lastAttemptAt ?? .distantPast
    return now >= last.addingTimeInterval(delay(forRetryCount: retryCount).timeInterval)
}
```

Because the timing is derived from **persisted** state, backoff is correct even if the app is relaunched between attempts — there is no in-memory timer to lose.

## The cutoff (dead-lettering)

`shouldRetry(retryCount:)` returns `retryCount < maxRetryCount` (default 5). Once an event has failed `maxRetryCount` times it is **no longer requeued** — it remains a durable `failed` record (a dead letter) rather than being dropped or retried forever. This bounds server load and keeps a permanent audit trail.

## How retries actually run

There is no separate retry timer. Every upload run (manual `flush()`, a reconnect drain, or a `BGTaskScheduler` wake-up) begins by **requeuing due failures**:

```swift
private func requeueDueFailures(now: Date) async {
    let failed = (try? await repository.failedEvents()) ?? []
    let due = failed
        .filter { policy.isDue(retryCount: $0.retryCount, lastAttemptAt: $0.lastAttemptAt, now: now) }
        .map(\.id)
    if !due.isEmpty { try? await repository.mark(due, as: .pending) }
}
```

Requeued events return to `pending` and are uploaded in the same run. If they fail again, `markFailed` bumps `retryCount` (lengthening the next backoff) and re-stamps `lastAttemptAt`.

## Interaction with connectivity

Retry timing and connectivity are independent gates:

- **Offline:** `flush()` is suppressed entirely — no retries burn their backoff against a network we know is down.
- **Reconnect:** the offline→online transition triggers a drain, which requeues due failures and uploads pending events.

This keeps the retry budget for genuine server failures, not for known-offline periods.

## Testing the schedule deterministically

Retry tests never wait on wall-clock time. They control `lastAttemptAt` (e.g. "an hour ago" vs "just now") and let the policy compare against the real `now`, so due/not-due is decided by data. Coverage includes the 1/2/4/8-minute schedule, the overflow cap, the max-retry cutoff, and requeue behavior (due → retried, fresh → skipped, exhausted → stays failed, re-fail → `retryCount` grows). See [`TESTING.md`](TESTING.md).

## Possible improvements

- **Jitter** — add randomness to the delay to avoid a thundering herd of simultaneous retries.
- **Per-error policy** — distinguish retryable (5xx/timeout) from permanent (4xx) failures.
