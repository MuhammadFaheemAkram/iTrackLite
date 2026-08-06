//
//  SampleAppApp.swift
//  SampleApp
//
//  Created by BitFuse on 06/08/2026.
//

import SwiftUI
import TrackLite

@main
struct SampleAppApp: App {

    init() {
        // Integrate the SDK exactly as a host app would, at launch.
        TrackLite.initialize(
            config: TrackLiteConfig(
                apiKey: "demo_key",
                debugMode: true
            )
        )
        // Register periodic background uploads (see Info.plist for the permitted
        // task identifier and the Background processing mode).
        TrackLite.registerBackgroundUploads()
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
        }
    }
}
