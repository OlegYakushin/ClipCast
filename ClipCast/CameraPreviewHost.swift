//
//  CameraPreviewHost.swift
//  ScreenRecorder
//
//  Created by Oleg Yakushin on 27/8/25.
//

import SwiftUI
import AVFoundation
import ReplayKit

import ReplayKit
import UIKit
import SwiftUI

struct CameraPreviewHost: UIViewRepresentable {
    let isEnabled: Bool
    let zoomIndex: Int // 0,1,2

    func makeUIView(context: Context) -> UIView {
        let container = UIView()
        container.clipsToBounds = true
        container.layer.cornerRadius = 12
        container.isUserInteractionEnabled = false
        return container
    }

    func updateUIView(_ container: UIView, context: Context) {
        let recorder = RPScreenRecorder.shared()
        recorder.isCameraEnabled = isEnabled

        // выключили — убираем превью
        guard isEnabled else {
            container.subviews.forEach { $0.removeFromSuperview() }
            return
        }

        // камера включена — берём вью
        guard let cameraView = recorder.cameraPreviewView else {
            // на некоторых моделях камера появляется чуть позже
            container.subviews.forEach { $0.removeFromSuperview() }
            return
        }

        // добавляем 1 раз и пинаем на весь контейнер
        if cameraView.superview !== container {
            cameraView.translatesAutoresizingMaskIntoConstraints = false
            container.addSubview(cameraView)
            NSLayoutConstraint.activate([
                cameraView.leadingAnchor.constraint(equalTo: container.leadingAnchor),
                cameraView.trailingAnchor.constraint(equalTo: container.trailingAnchor),
                cameraView.topAnchor.constraint(equalTo: container.topAnchor),
                cameraView.bottomAnchor.constraint(equalTo: container.bottomAnchor),
            ])
            cameraView.layer.cornerRadius = 12
            cameraView.clipsToBounds = true
        }

        // зум (скейл) — три шага
        let scale: CGFloat = [1.0, 1.2, 1.4][min(max(zoomIndex, 0), 2)]
        cameraView.transform = CGAffineTransform(scaleX: scale, y: scale)
    }
}

struct RecordButton: View {
    let isRecording: Bool
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            ZStack {
                Circle().fill(isRecording ? Color.red : Color.white)
                    .frame(width: 64, height: 64)
                Circle().stroke(.white.opacity(0.6), lineWidth: 3)
                    .frame(width: 72, height: 72)
            }
        }
        .buttonStyle(.plain)
    }
}

struct PrimaryToggleStyle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        Button {
            configuration.isOn.toggle()
        } label: {
            HStack(spacing: 8) {
                configuration.label
                Spacer(minLength: 0)
                Image(systemName: configuration.isOn ? "checkmark.circle.fill" : "circle")
            }
            .padding(.vertical, 10).padding(.horizontal, 14)
            .background(RoundedRectangle(cornerRadius: 12).fill(.ultraThinMaterial))
        }
        .buttonStyle(.plain)
    }
}

struct BlueCapsuleButton: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .padding(.vertical, 12)
            .background(Capsule().fill(Color.blue))
            .foregroundStyle(.white)
            .opacity(configuration.isPressed ? 0.85 : 1)
    }
}

struct GrayCapsuleButton: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .padding(.vertical, 12)
            .background(Capsule().fill(Color.white.opacity(0.12)))
            .foregroundStyle(.white)
            .opacity(configuration.isPressed ? 0.85 : 1)
    }
}
