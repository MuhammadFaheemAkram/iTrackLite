//
//  BackgroundUploadScheduler.swift
//  TrackLite
//
//  Created by BitFuse on 06/08/2026.
//

import Foundation

#if os(iOS)
@preconcurrency import BackgroundTasks

/// Wraps `BGTaskScheduler` to run periodic uploads while the app is backgrounded.
///
/// The host app must:
/// 1. list `com.bitfuse.tracklite.upload` under `BGTaskSchedulerPermittedIdentifiers`,
/// 2. enable the *Background processing* capability (`UIBackgroundModes`),
/// 3. call `TrackLite.registerBackgroundUploads()` at launch (before the app
///    finishes launching).
///
/// iOS decides when to actually run the task; we simply ask for it no sooner
/// than one `flushInterval` from now and reschedule after each run.
enum BackgroundUploadScheduler {

    /// The processing-task identifier. Must match the app's Info.plist entry.
    static let taskIdentifier = "com.bitfuse.tracklite.upload"

    /// Registers the launch handler. Returns `false` if the identifier isn't
    /// permitted (e.g. missing Info.plist entry) — registration is then a no-op.
    @discardableResult
    static func register(handler: @escaping @Sendable () async -> Void) -> Bool {
        BGTaskScheduler.shared.register(forTaskWithIdentifier: taskIdentifier, using: nil) { task in
            let work = Task {
                await handler()
                scheduleNext()
                task.setTaskCompleted(success: true)
            }
            task.expirationHandler = { work.cancel() }
        }
    }

    /// Requests the next background run no sooner than `interval` from now.
    static func scheduleNext(after interval: TimeInterval = 900) {
        let request = BGProcessingTaskRequest(identifier: taskIdentifier)
        request.earliestBeginDate = Date(timeIntervalSinceNow: interval)
        request.requiresNetworkConnectivity = true
        request.requiresExternalPower = false
        try? BGTaskScheduler.shared.submit(request)
    }
}
#endif
