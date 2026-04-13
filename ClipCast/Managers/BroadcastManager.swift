//
//  BroadcastManager.swift
//  ScreenRecorder
//
//  Created by Oleg Yakushin on 25/8/25.
//

import ReplayKit
import UIKit

final class BroadcastManager: NSObject, RPBroadcastActivityViewControllerDelegate {
    static let shared = BroadcastManager()
    private var controller: RPBroadcastController?
    private(set) var isBroadcasting = false
    
    func start(from presenter: UIViewController,
               preferredExtension: String,
               onStarted: @escaping () -> Void,
               onError: @escaping (Error) -> Void) {
        RPBroadcastActivityViewController.load(withPreferredExtension: preferredExtension) { [weak self] avc, err in
            guard let self else { return }
            if let err { onError(err); return }
            guard let avc else {
                onError(NSError(domain: "Broadcast", code: -10,
                                userInfo: [NSLocalizedDescriptionKey: "Не удалось открыть Broadcast UI"]))
                return
            }
            avc.delegate = self
            presenter.present(avc, animated: true)
            self.onStartedCallback = onStarted
            self.onErrorCallback = onError
        }
    }

    private var onStartedCallback: (() -> Void)?
    private var onErrorCallback: ((Error) -> Void)?

    // RPBroadcastActivityViewControllerDelegate
    func broadcastActivityViewController(_ broadcastActivityViewController: RPBroadcastActivityViewController,
                                         didFinishWith broadcastController: RPBroadcastController?, error: Error?) {
        broadcastActivityViewController.dismiss(animated: true)
        if let error {
            onErrorCallback?(error)
            onStartedCallback = nil; onErrorCallback = nil
            return
        }
        guard let bc = broadcastController else {
            onErrorCallback?(NSError(domain: "Broadcast", code: -11,
                                     userInfo: [NSLocalizedDescriptionKey: "Контроллер трансляции не получен"]))
            onStartedCallback = nil; onErrorCallback = nil
            return
        }
        self.controller = bc
        bc.startBroadcast { [weak self] err in
            if let err { self?.onErrorCallback?(err) }
            else { self?.isBroadcasting = true; self?.onStartedCallback?() }
            self?.onStartedCallback = nil; self?.onErrorCallback = nil
        }
    }

    func stop(completion: @escaping (Error?) -> Void) {
        guard let c = controller, isBroadcasting else { completion(nil); return }
        c.finishBroadcast { [weak self] err in
            self?.isBroadcasting = false
            completion(err)
        }
    }
}
