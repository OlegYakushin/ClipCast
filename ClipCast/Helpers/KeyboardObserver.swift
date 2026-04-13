
import Foundation
import Combine
import UIKit

final class KeyboardObserver: ObservableObject {
    @Published var height: CGFloat = 0
    private var bag = Set<AnyCancellable>()

    init() {
        let nc = NotificationCenter.default
        nc.publisher(for: UIResponder.keyboardWillChangeFrameNotification)
            .merge(with: nc.publisher(for: UIResponder.keyboardWillShowNotification))
            .sink { [weak self] note in
                guard let self else { return }
                let end = note.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? CGRect ?? .zero
                let screenH = UIScreen.main.bounds.height
                let h = max(0, screenH - end.minY)
                self.height = h   // «сырая» высота, хватит для паддинга
            }
            .store(in: &bag)

        nc.publisher(for: UIResponder.keyboardWillHideNotification)
            .sink { [weak self] _ in self?.height = 0 }
            .store(in: &bag)
    }
}
