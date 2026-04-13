import SwiftUI

@MainActor
final class SubscriptionManager: ObservableObject {
    @Published var purchased: Bool = true

    init() {}

    func restorePurchases() async {}

    func updateSubscriptionStatus() async {}
}
