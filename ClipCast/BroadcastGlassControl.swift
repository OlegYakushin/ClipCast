//
//  BroadcastGlassControl.swift
//  ScreenRecorder
//
//  Created by Oleg Yakushin on 26/8/25.
//

import SwiftUI
import ReplayKit
import SwiftUI

struct BroadcastImageToggle: View {
    let extensionBundleId: String
    let offImageName: String
    let onImageName: String
    var size: CGSize = .init(width: 360, height: 64)

    @Binding var isRecording: Bool
    var onStarted: (() -> Void)? = nil
    var onStopped: (() -> Void)? = nil

    var body: some View {
        ZStack {
           
            HStack {
                Image(isRecording ? onImageName : offImageName)
                    .resizable()
                    .frame(width: 48 * sizeScreen(), height: 48 * sizeScreen())
                    .contentShape(Rectangle())
                Spacer()
                Image(isRecording ? "endRecord" : "startRecord")
                    .resizable()
                    .frame(width: 145 * sizeScreen(), height: 48 * sizeScreen())
                    .contentShape(Rectangle())
            }
            
            BroadcastPicker(preferredExtension: extensionBundleId)
                .tint(Color.white)
                .frame(width: 360, height: 64)
                .opacity(0.08)
                .zIndex(10)
           
        }
        .onAppear {
            syncCaptureState()
            NotificationCenter.default.addObserver(
                forName: UIScreen.capturedDidChangeNotification,
                object: nil, queue: .main
            ) { _ in
                let before = isRecording
                syncCaptureState()
                if !before && isRecording { onStarted?() }
                if before && !isRecording { onStopped?() }
            }
        }
    }

    private func syncCaptureState() {
        isRecording = UIScreen.main.isCaptured
    }
}

import SwiftUI
import ReplayKit

// Подкласс, который растягивает внутреннюю UIButton на весь размер
final class StretchyBroadcastPickerView: RPSystemBroadcastPickerView {
    override func layoutSubviews() {
        super.layoutSubviews()
        expandInternalButton()
    }

    private func expandInternalButton() {
        guard let button = findButton(in: self) else { return }
        // прячем стандартный визуал
        button.setImage(UIImage(), for: .normal)
        button.tintColor = .clear
        button.backgroundColor = .clear
        // растягиваем
        button.frame = bounds
        button.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        button.isUserInteractionEnabled = true
    }

    private func findButton(in v: UIView) -> UIButton? {
        for sub in v.subviews {
            if let b = sub as? UIButton { return b }
            if let deep = findButton(in: sub) { return deep }
        }
        return nil
    }
}

struct BroadcastPickerHotspot: UIViewRepresentable {
    let preferredExtension: String

    func makeUIView(context: Context) -> StretchyBroadcastPickerView {
        let picker = StretchyBroadcastPickerView()
        picker.preferredExtension = preferredExtension
        picker.showsMicrophoneButton = true
        picker.backgroundColor = .clear
        picker.tintColor = .clear
        return picker
    }

    func updateUIView(_ uiView: StretchyBroadcastPickerView, context: Context) {
        // на всякий случай ещё раз тянем кнопку
        uiView.setNeedsLayout()
        uiView.layoutIfNeeded()
    }
}

import SwiftUI
import ReplayKit
import UIKit

// Храним ссылку на внутреннюю кнопку пикера и жмём её по запросу
final class BroadcastPickerTapper {
    static let shared = BroadcastPickerTapper()
    weak var systemButton: UIButton?
    @discardableResult
    func trigger() -> Bool {
        guard let btn = systemButton else { return false }
        DispatchQueue.main.async { btn.sendActions(for: .touchUpInside) }
        return true
    }
}

// Пикер, который прячет всю свою графику и растягивает кнопку на весь bounds
final class StealthBroadcastPickerView: RPSystemBroadcastPickerView {
    override func layoutSubviews() {
        super.layoutSubviews()
        hideAllVisualsAndStretchButton()
    }
    private func hideAllVisualsAndStretchButton() {
        func hide(_ v: UIView) {
            for sub in v.subviews {
                if let iv = sub as? UIImageView { iv.image = nil; iv.isHidden = true }
                if let lb = sub as? UILabel { lb.text = nil; lb.isHidden = true }
                if let b = sub as? UIButton {
                    b.setImage(UIImage(), for: .normal)
                    b.setBackgroundImage(UIImage(), for: .normal)
                    b.setTitle("", for: .normal)
                    b.tintColor = .clear
                    b.backgroundColor = .clear
                    b.frame = bounds
                    b.autoresizingMask = [.flexibleWidth, .flexibleHeight]
                    BroadcastPickerTapper.shared.systemButton = b // сохраняем кнопку
                }
                hide(sub)
            }
        }
        hide(self)
    }
}

// SwiftUI-вью, которое добавляет скрытый пикер куда-нибудь в иерархию
struct HiddenBroadcastPicker: UIViewRepresentable {
    let preferredExtension: String
    func makeUIView(context: Context) -> StealthBroadcastPickerView {
        let v = StealthBroadcastPickerView(frame: .zero)
        v.preferredExtension = preferredExtension
        v.showsMicrophoneButton = true     // если нужен переключатель микрофона внутри системного окна
        v.backgroundColor = .clear
        v.tintColor = .clear
        return v
    }
    func updateUIView(_ uiView: StealthBroadcastPickerView, context: Context) { }
}
import SwiftUI

import SwiftUI
import ReplayKit

struct BroadcastStartStopButton: View {
    let preferredExtension: String
    let offIcon: String          // слева: когда записи НЕТ
    let onIcon:  String          // слева: когда запись ИДЁТ
    var leftSize: CGSize = .init(width: 220, height: 64)

    @Binding var isRecording: Bool
    var onStarted: (() -> Void)? = nil
    var onStopped: (() -> Void)? = nil

    // таймер
    @State private var startDate: Date?
    @State private var elapsed: TimeInterval = 0
    @State private var timer: Timer?

    var body: some View {
        HStack(spacing: 12) {
        
                Image(isRecording ? onIcon : offIcon)
                    .resizable()
                    .frame(width: leftSize.width, height: leftSize.height)
       

            // ЦЕНТР: таймер (идёт только во время записи)
            Text(timeString(from: elapsed))
                .font(.custom("Poppins-Regular", size: 16 * sizeScreen()))
                .foregroundStyle(.white.opacity(0.9))
                .frame(minWidth: 96 * sizeScreen(), alignment: .center)

            Button {
                // жмём скрытый RPSystemBroadcastPickerView; если что — fallback на официальный контроллер
                if !BroadcastPickerTapper.shared.trigger() {
                    presentBroadcastActivityViewController(preferredExtension: preferredExtension)
                }
            } label: {
                Image(isRecording ? "endRecord" : "startRecord")
                    .resizable()
                    .frame(width: 145 * sizeScreen(), height: 48 * sizeScreen())
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
        // скрытый пикер просто должен присутствовать в иерархии (к нему «тянется» tapper)
        .background(
            HiddenBroadcastPicker(preferredExtension: preferredExtension)
                .frame(width: 1, height: 1)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        )
        .onAppear {
            syncCaptureState()            // установить начальное состояние
            observeCaptureChanges()       // слушать старт/стоп системы
        }
        .onChange(of: isRecording) { rec in
            rec ? startTimer() : stopTimer()
        }
    }

    // MARK: - capture state & timer

    private func syncCaptureState() {
        let was = isRecording
        isRecording = UIScreen.main.isCaptured
        if !was && isRecording { onStarted?(); startTimer() }
        if  was && !isRecording { onStopped?(); stopTimer() }
    }

    private func observeCaptureChanges() {
        NotificationCenter.default.addObserver(
            forName: UIScreen.capturedDidChangeNotification,
            object: nil, queue: .main
        ) { _ in
            let before = isRecording
            isRecording = UIScreen.main.isCaptured
            if !before && isRecording { onStarted?(); startTimer() }
            if  before && !isRecording { onStopped?(); stopTimer() }
        }
    }

    private func startTimer() {
        stopTimer()
        startDate = Date()
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { _ in
            elapsed = Date().timeIntervalSince(startDate ?? Date())
        }
    }

    private func stopTimer() {
        timer?.invalidate(); timer = nil
        elapsed = 0
    }

    private func timeString(from t: TimeInterval) -> String {
        let s = max(0, Int(t))
        let h = s / 3600, m = (s % 3600) / 60, sec = s % 60
        return String(format: "%02d:%02d:%02d", h, m, sec)
    }
}
import ReplayKit
import UIKit

func presentBroadcastActivityViewController(preferredExtension: String) {
    RPBroadcastActivityViewController.load(withPreferredExtension: preferredExtension) { avc, err in
        guard let avc, err == nil, let vc = topViewController() else { return }
        vc.present(avc, animated: true)
    }
}

private func topViewController(base: UIViewController? = nil) -> UIViewController? {
    let base = base ?? UIApplication.shared.connectedScenes
        .compactMap { $0 as? UIWindowScene }
        .flatMap { $0.windows }
        .first { $0.isKeyWindow }?
        .rootViewController
    if let nav = base as? UINavigationController { return topViewController(base: nav.visibleViewController) }
    if let tab = base as? UITabBarController { return topViewController(base: tab.selectedViewController) }
    if let presented = base?.presentedViewController { return topViewController(base: presented) }
    return base
}
