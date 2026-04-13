//
//  PlayerView.swift
//  ScreenRecorder
//
//  Created by Oleg Yakushin on 27/8/25.
//

import SwiftUI
import AVFoundation
import ReplayKit

struct PlayerView: UIViewRepresentable {
    let player: AVPlayer
    func makeUIView(context: Context) -> PlayerContainer { PlayerContainer() }
    func updateUIView(_ uiView: PlayerContainer, context: Context) {
        uiView.playerLayer.player = player
    }

    final class PlayerContainer: UIView {
        override static var layerClass: AnyClass { AVPlayerLayer.self }
        var playerLayer: AVPlayerLayer { layer as! AVPlayerLayer }
        override init(frame: CGRect) {
            super.init(frame: frame)
            playerLayer.videoGravity = .resizeAspect
        }
        required init?(coder: NSCoder) { fatalError() }
    }
}

import AVKit

struct AirPlayPicker: UIViewRepresentable {
    func makeUIView(context: Context) -> AVRoutePickerView {
        let v = AVRoutePickerView()
        v.prioritizesVideoDevices = true
        v.tintColor = .white
        v.activeTintColor = .systemBlue
        return v
    }
    func updateUIView(_ uiView: AVRoutePickerView, context: Context) {}
}
import SwiftUI
import AVFoundation
import AVKit

struct PlayerControls: View {
    let player: AVPlayer

    @State private var isPlaying = false
    @State private var duration: Double = 0
    @State private var current: Double  = 0
    @State private var observing = false
    @State private var timeToken: Any?

    var body: some View {
        VStack(spacing: 10) {
            // прогресс
            HStack {
                Text(fmt(current)).font(.caption).monospacedDigit().foregroundColor(.white.opacity(0.8))
                Slider(value: $current, in: 0...(duration > 0 ? duration : 1), onEditingChanged: sliderChanged)
                    .tint(.white)
                Text(fmt(duration)).font(.caption).monospacedDigit().foregroundColor(.white.opacity(0.8))
            }

            // кнопки
            HStack(spacing: 22) {
                Button(action: { skip(-10) }) {
                    Image(systemName: "gobackward.10")
                        .font(.system(size: 22, weight: .semibold))
                }

                Button(action: togglePlay) {
                    Image(systemName: isPlaying ? "pause.fill" : "play.fill")
                        .font(.system(size: 28, weight: .semibold))
                }

                Button(action: { skip(+10) }) {
                    Image(systemName: "goforward.10")
                        .font(.system(size: 22, weight: .semibold))
                }

                Spacer()

                // AirPlay
                AirPlayPicker()
                    .frame(width: 28, height: 28)
            }
            .foregroundColor(.white)
        }
        .padding(12)
        .background(.black.opacity(0.25), in: RoundedRectangle(cornerRadius: 14))
        .onAppear{attachObservers()}
        .onDisappear{detachObservers()}
    }

    // MARK: helpers

    private func attachObservers() {
        guard !observing else { return }
        observing = true

        player.allowsExternalPlayback = true

        // длительность
        if let item = player.currentItem {
            if item.status == .readyToPlay {
                duration = max(0, CMTimeGetSeconds(item.duration))
            }
            item.observe(\.status, options: [.new, .initial]) { item, _ in
                if item.status == .readyToPlay {
                    duration = max(0, CMTimeGetSeconds(item.duration))
                }
            }
        }

        // текущая позиция
        let token = player.addPeriodicTimeObserver(forInterval: CMTime(seconds: 0.25, preferredTimescale: 600),
                                                   queue: .main) { t in
            current = CMTimeGetSeconds(t)
            if let item = player.currentItem {
                duration = max(duration, CMTimeGetSeconds(item.duration))
            }
        }
        timeToken = token

        // окончание воспроизведения
        NotificationCenter.default.addObserver(forName: .AVPlayerItemDidPlayToEndTime,
                                               object: player.currentItem, queue: .main) { _ in
            isPlaying = false
        }
    }

    private func detachObservers() {
        if let token = timeToken { player.removeTimeObserver(token); timeToken = nil }
        NotificationCenter.default.removeObserver(self)
        observing = false
    }

    private func togglePlay() {
        if isPlaying {
            player.pause()
        } else {
            player.play()
        }
        isPlaying.toggle()
    }

    private func skip(_ seconds: Double) {
        let d = duration > 0 ? duration : 0
        let cur = CMTimeGetSeconds(player.currentTime())
        let target = max(0, min(d, cur + seconds))
        player.seek(to: CMTime(seconds: target, preferredTimescale: 600),
                    toleranceBefore: .zero, toleranceAfter: .zero)
        current = target
    }

    private func sliderChanged(_ editing: Bool) {
        if !editing {
            player.seek(to: CMTime(seconds: current, preferredTimescale: 600),
                        toleranceBefore: .zero, toleranceAfter: .zero)
        }
    }

    private func fmt(_ t: Double) -> String {
        guard t.isFinite, t >= 0 else { return "00:00" }
        let s = Int(t)
        let m = (s / 60) % 60
        let h = s / 3600
        let ss = s % 60
        return h > 0 ? String(format: "%d:%02d:%02d", h, m, ss)
                     : String(format: "%02d:%02d", m, ss)
    }
}
import SwiftUI
import AVFoundation

struct VideoControlsOverlay: View {
    let player: AVPlayer
    @Binding var isVisible: Bool
    @Binding var isMuted: Bool
    var onMore: () -> Void

    @State private var isPlaying = false
    @State private var current: Double = 0
    @State private var duration: Double = 0
    @State private var timeToken: Any?
    @State private var hideWork: DispatchWorkItem?

    var body: some View {
        ZStack {
            // TOP BAR
            HStack {
                AirPlayPickerSmall()
                    .frame(width: 28, height: 28)
                Spacer()
                Button {
                    isMuted.toggle()
                    player.isMuted = isMuted
                } label: {
                    Image(systemName: isMuted ? "speaker.slash.fill" : "speaker.wave.2.fill")
                        .font(.system(size: 18, weight: .semibold))
                }
            }
            .padding(.horizontal, 14).padding(.top, 14)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            // CENTER
            HStack(spacing: 28) {
                Button { skip(-10) } label: {
                    Image(systemName: "gobackward.10").font(.system(size: 28, weight: .semibold))
                }
                Button { togglePlay() } label: {
                    Image(systemName: isPlaying ? "pause.fill" : "play.fill")
                        .font(.system(size: 44, weight: .semibold))
                }
                Button { skip(+10) } label: {
                    Image(systemName: "goforward.10").font(.system(size: 28, weight: .semibold))
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)

            // BOTTOM BAR
            HStack(spacing: 10) {
                Text(fmt(current)).monospacedDigit().foregroundColor(.white.opacity(0.9))
                    .font(.system(size: 12, weight: .medium))
                Slider(value: Binding(
                    get: { current },
                    set: { val in current = val }
                ), in: 0...(duration > 0 ? duration : 1), onEditingChanged: { editing in
                    if !editing {
                        seek(to: current)
                        scheduleAutoHide()
                    } else {
                        cancelAutoHide()
                    }
                })
                .tint(.white)

                // оставшееся время (со знаком «-» как на макете)
                Text("-" + fmt(max(0, duration - current)))
                    .monospacedDigit()
                    .foregroundColor(.white.opacity(0.9))
                    .font(.system(size: 12, weight: .medium))

                Button(action: onMore) {
                    Image(systemName: "ellipsis.circle")
                        .font(.system(size: 18, weight: .semibold))
                }
            }
            .padding(.horizontal, 14).padding(.bottom, 10)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
        }
        .foregroundColor(.white)
        .padding(8)
        .background(Color.black.opacity(0.001)) // чтобы ловить тапы, но визуально невидимо
        .onAppear { attachObservers(); scheduleAutoHide() }
        .onDisappear { detachObservers() }
        .transition(.opacity)
        .animation(.easeInOut(duration: 0.2), value: isVisible)
        .onTapGesture { /* поглотить тапы, чтобы не ушли вверх */ }
    }

    // MARK: helpers
    private func attachObservers() {
        if timeToken == nil {
            let token = player.addPeriodicTimeObserver(
                forInterval: CMTime(seconds: 0.2, preferredTimescale: 600),
                queue: .main
            ) { t in
                current = CMTimeGetSeconds(t)
                if let item = player.currentItem {
                    let d = CMTimeGetSeconds(item.duration)
                    if d.isFinite { duration = d }
                }
                if isPlaying { scheduleAutoHide() }
            }
            timeToken = token
        }
        if let item = player.currentItem, item.status == .readyToPlay {
            duration = max(0, CMTimeGetSeconds(item.duration))
            current = CMTimeGetSeconds(player.currentTime())
        }
        isMuted = player.isMuted
        isPlaying = player.rate > 0.01
    }

    private func detachObservers() {
      
    }

    private func togglePlay() {
        if isPlaying { player.pause() } else { player.play() }
        isPlaying.toggle()
        scheduleAutoHide()
    }

    private func skip(_ seconds: Double) {
        let cur = CMTimeGetSeconds(player.currentTime())
        let tgt = max(0, min(duration, cur + seconds))
        seek(to: tgt)
        scheduleAutoHide()
    }

    private func seek(to sec: Double) {
        player.seek(to: CMTime(seconds: sec, preferredTimescale: 600),
                    toleranceBefore: .zero, toleranceAfter: .zero)
    }

    private func fmt(_ t: Double) -> String {
        guard t.isFinite else { return "00:00" }
        let s = Int(t)
        let m = (s / 60) % 60
        let h = s / 3600
        let ss = s % 60
        return h > 0 ? String(format: "%d:%02d:%02d", h, m, ss)
                     : String(format: "%02d:%02d", m, ss)
    }

    private func scheduleAutoHide() {
        cancelAutoHide()
        guard isVisible, isPlaying else { return }
        let work = DispatchWorkItem { withAnimation { isVisible = false } }
        hideWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 3.0, execute: work)
    }
    private func cancelAutoHide() { hideWork?.cancel(); hideWork = nil }
}
import AVKit

struct AirPlayPickerSmall: UIViewRepresentable {
    func makeUIView(context: Context) -> AVRoutePickerView {
        let v = AVRoutePickerView()
        v.prioritizesVideoDevices = true
        v.tintColor = .white
        v.activeTintColor = .systemBlue
        v.backgroundColor = .clear
        return v
    }
    func updateUIView(_ uiView: AVRoutePickerView, context: Context) {}
}
