//
//  ClipCastApp.swift
//  ClipCast
//
//  Created by Oleg Yakushin on 25/8/25.
//

import SwiftUI

@main
struct ClipCastApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    
    @StateObject private var recordings = RecordingStore()
      var body: some Scene {
          WindowGroup {
              RootView()
                  .environmentObject(recordings)
          }
      }
  }

class AppDelegate: NSObject, UIApplicationDelegate {
    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey : Any]? = nil) -> Bool {
        AppsFlyerManager.shared.start()
        return true
    }

    func applicationDidBecomeActive(_ application: UIApplication) {
        AppsFlyerManager.shared.applicationDidBecomeActive()
    }
}
