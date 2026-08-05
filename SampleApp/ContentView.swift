//
//  ContentView.swift
//  SampleApp
//
//  Created by BitFuse on 06/08/2026.
//

import SwiftUI
import TrackLite

/// Root of the sample app.
///
/// Its only job is to demonstrate and debug the TrackLite SDK, so it opens
/// straight onto the debug dashboard.
struct ContentView: View {
    var body: some View {
        DebugDashboardView()
    }
}

#Preview {
    ContentView()
}
