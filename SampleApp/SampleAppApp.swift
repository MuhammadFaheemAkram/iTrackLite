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
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
        }
    }
}
