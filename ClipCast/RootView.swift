//
//  RootView.swift
//  ClipCast
//
//  Created by Oleg Yakushin on 25/8/25.
//

import SwiftUI

struct RootView: View {
    @EnvironmentObject var store: RecordingStore
    @AppStorage("hasSeenOnboarding") var hasSeenOnboarding: Bool = false
    
    var body: some View {
        if hasSeenOnboarding {
            HomeView()
                .environmentObject(store)
        } else {
            OnboardingView()
        }
    }
}
