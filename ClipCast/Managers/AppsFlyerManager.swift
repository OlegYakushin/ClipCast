

import Foundation
import AppsFlyerLib

class AppsFlyerManager: NSObject, AppsFlyerLibDelegate {
    
    static let shared = AppsFlyerManager()
    
    private override init() {
        super.init()
        AppsFlyerLib.shared().delegate = self
        AppsFlyerLib.shared().isDebug = false
        AppsFlyerLib.shared().appsFlyerDevKey = "Cm8r9hE5umh6MgdQiVeTqP"
        AppsFlyerLib.shared().appleAppID = "6749899260"
    }

    func start() {
        AppsFlyerLib.shared().start()
    }

    func applicationDidBecomeActive() {
        AppsFlyerLib.shared().start()
    }

    func onConversionDataSuccess(_ data: [AnyHashable : Any]) {
        print("🔹 Conversion data success: \(data)")
    }

    func onConversionDataFail(_ error: Error) {
        print("❌ Conversion data error: \(error.localizedDescription)")
    }
}
