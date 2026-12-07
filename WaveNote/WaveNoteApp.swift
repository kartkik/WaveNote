//
//  WaveNoteApp.swift
//  WaveNote
//
//  Created by twixx on 09/06/26.
//

import SwiftUI

@main
struct VoicePadApp: App {
    init() {
        _ = ReminderService.shared
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .task { await SubscriptionStore.shared.start() }
        }
    }
}
