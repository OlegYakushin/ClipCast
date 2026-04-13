//
//  SwiftUIView.swift
//  ScreenRecorder
//
//  Created by Oleg Yakushin on 25/8/25.
//

import SwiftUI

import AVKit
import SwiftUI

struct VideoPlayerView: UIViewControllerRepresentable { let url: URL; func makeUIViewController(context: Context) -> AVPlayerViewController { let c = AVPlayerViewController(); c.player = AVPlayer(url: url); return c } ; func updateUIViewController(_ uiViewController: AVPlayerViewController, context: Context) {} }
struct ShareSheet: UIViewControllerRepresentable { let items: [Any]; func makeUIViewController(context: Context) -> UIActivityViewController { UIActivityViewController(activityItems: items, applicationActivities: nil) } ; func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {} }

// ───────────────────────────────────────────────────────────────────────────────
// FILE: HomeView.swift — запись экрана → экран реакции → компоновка
import SwiftUI

struct RecordingRow: View {
    let item: RecordingItem
    var play: () -> Void
    var share: () -> Void
    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "film").font(.title2).frame(width: 32)
            VStack(alignment: .leading) { Text(item.title).font(.subheadline).bold(); Text(item.composedURL?.lastPathComponent ?? item.screenURL.lastPathComponent).lineLimit(1).font(.caption).foregroundStyle(.secondary) }
            Spacer()
            Button(action: play) { Image(systemName: "play.circle") }
            Button(action: share) { Image(systemName: "square.and.arrow.up") }
        }.padding(12).background(RoundedRectangle(cornerRadius: 12).fill(.ultraThinMaterial))
    }
}

import SwiftUI

struct ReactionCaptureView: View {
    let screenURL: URL
    var onFinish: (URL?) -> Void
    @StateObject private var cam = CameraRecorder()
    @State private var countdown = 3
    @State private var isCounting = false
    @State private var player = AVPlayer()

    var body: some View {
        NavigationView {
            VStack(spacing: 12) {
                // Вверху — мини‑плеер исходника (по желанию)
                VideoPlayerView(url: screenURL).frame(height: 180)

                ZStack {
                    CameraPreviewView(layer: cam.previewLayer)
                        .clipShape(RoundedRectangle(cornerRadius: 16))
                        .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(.white.opacity(0.3)))
                    if isCounting { Text("\(countdown)").font(.largeTitle).bold().padding(16).background(.ultraThinMaterial, in: Circle()) }
                }
                .frame(height: 300)

                HStack(spacing: 16) {
                    Button { startCountdown() } label: { Label("Записать реакцию", systemImage: "record.circle.fill") }
                        .buttonStyle(.borderedProminent).disabled(cam.isRecording || isCounting)
                    Button { stopAndFinish() } label: { Label("Готово", systemImage: "checkmark.circle") }
                        .buttonStyle(.bordered)
                }
            }
            .padding()
            .navigationTitle("Reaction")
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Отмена") { onFinish(nil) } } }
        }
    }

    private func startCountdown() {
        isCounting = true; countdown = 3
        Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { t in
            if countdown == 1 { t.invalidate(); isCounting = false; cam.start() } else { countdown -= 1 }
        }
    }

    private func stopAndFinish() { cam.stop { url in onFinish(url) } }
}




import Foundation

extension URL: Identifiable {
    public var id: String { absoluteString }
}

import SwiftUI

struct BroadcastStarterView: UIViewControllerRepresentable {
    let preferredExtension: String
    var onStarted: () -> Void
    var onError: (Error) -> Void

    func makeUIViewController(context: Context) -> UIViewController {
        let vc = UIViewController()
        
        DispatchQueue.main.async {
            BroadcastManager.shared.start(from: vc, preferredExtension: preferredExtension) {
                onStarted()
            } onError: { error in
                onError(error)
            }
        }
        return vc
    }
    func updateUIViewController(_ uiViewController: UIViewController, context: Context) {}
}

import UIKit

private func presenterVC() -> UIViewController? {
    UIApplication.shared.connectedScenes
        .compactMap { $0 as? UIWindowScene }
        .flatMap { $0.windows }
        .first { $0.isKeyWindow }?
        .rootViewController
}

enum VideoSource { case myRecordings, gallery }

struct SelectSourceSheetGeneric: View {
    var pick: (VideoSource) -> Void
    var dismiss: () -> Void

    var body: some View {
        VStack(spacing: 18) {
            Capsule().fill(.white.opacity(0.6)).frame(width: 44, height: 5).padding(.top, 8)
            Text("Select video source").font(.system(size: 22, weight: .semibold))
                .frame(maxWidth: .infinity, alignment: .leading)
            Text("Add face reaction or voice to videos.")
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)

            SourceRow(icon: "display", title: "My Recordings", subtitle: "Inside the application") {
                pick(.myRecordings); dismiss()
            }
            SourceRow(icon: "photo.on.rectangle", title: "Gallery", subtitle: "Import from phone") {
                pick(.gallery); dismiss()
            }
            Spacer(minLength: 12)
        }
        .padding(20)
        .background(.ultraThinMaterial)
        .presentationDetents([.fraction(0.42), .medium])
        .presentationDragIndicator(.visible)
    }
}

private struct SourceRow: View {
    let icon: String; let title: String; let subtitle: String; let action: () -> Void
    var body: some View {
        Button(action: action) {
            HStack(spacing: 14) {
                ZStack {
                    RoundedRectangle(cornerRadius: 16).fill(.white.opacity(0.08)).frame(width: 56, height: 56)
                    Image(systemName: icon).font(.title3)
                }
                VStack(alignment: .leading, spacing: 4) {
                    Text(title).font(.headline)
                    Text(subtitle).foregroundStyle(.secondary).font(.subheadline)
                }
                Spacer()
                Image(systemName: "chevron.right").foregroundStyle(.secondary)
            }
            .padding(14)
            .background(RoundedRectangle(cornerRadius: 24).strokeBorder(.white.opacity(0.18), lineWidth: 1))
        }
        .buttonStyle(.plain)
    }
}

import AVFoundation

struct SelectVideoGridGeneric: View {
    let items: [RecordingItem]
    var onPick: (URL) -> Void
    @Environment(\.dismiss) private var dismiss

    private let cols = [GridItem(.flexible(), spacing: 16),
                        GridItem(.flexible(), spacing: 16)]

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Button { dismiss() } label: { Image(systemName: "chevron.left") }
                Spacer()
                Text("Select video").font(.title3).bold()
                Spacer().frame(width: 24)
            }
            .padding(.horizontal).padding(.top, 8)

            ScrollView {
                LazyVGrid(columns: cols, spacing: 16) {
                    ForEach(items) { item in
                        RecordingCard(url: item.composedURL ?? item.screenURL) {
                            dismiss(); onPick(item.composedURL ?? item.screenURL)
                        }
                    }
                }
                .padding(16)
            }
        }
    }
}

private struct RecordingCard: View {
    let url: URL
    var onTap: () -> Void

    @State private var duration: String = "--:--"
    @State private var size: String = "-- MB"
    @State private var isToday: Bool = false

    var body: some View {
        Button(action: onTap) {
            VStack(alignment: .leading, spacing: 8) {
                ZStack {
                    RoundedRectangle(cornerRadius: 22).fill(.white.opacity(0.06))
                    Image(systemName: "film").font(.largeTitle).foregroundStyle(.white.opacity(0.8))
                    if isToday {
                        Text("Today").font(.caption).bold()
                            .padding(.horizontal, 10).padding(.vertical, 6)
                            .background(.black.opacity(0.28), in: Capsule())
                            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                            .padding(10)
                    }
                }
                .frame(height: 140)

                Text("Recording").font(.headline)
                HStack {
                    Text(duration)
                    Text(size).padding(.leading, 8)
                }
                .font(.caption).foregroundStyle(.secondary)
            }
            .padding(12)
            .background(RoundedRectangle(cornerRadius: 24).strokeBorder(.white.opacity(0.20), lineWidth: 1))
        }
        .buttonStyle(.plain)
        .onAppear { loadMeta() }
    }

    private func loadMeta() {
        let asset = AVURLAsset(url: url)
        let seconds = Int(CMTimeGetSeconds(asset.duration).rounded())
        let m = seconds / 60, s = seconds % 60
        duration = String(format: "00:%02d:%02d", m, s)

            //  if let fileSize = (try? FileManager.default.attributesOfItem(atPath: url.path))[.size] as? NSNumber {
      //      size = String(format: "%.2f MB", fileSize.doubleValue / (1024*1024))
     //   }
        if let created = (try? url.resourceValues(forKeys: [.creationDateKey]))?.creationDate {
            isToday = Calendar.current.isDateInToday(created)
        }
    }
}



enum EditorTab: String, CaseIterable { case face = "Face Cam", voice = "Commentary" }

struct EditorHubView: View {
    let url: URL
    var onExport: (URL) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var tab: EditorTab = .face

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Button { dismiss() } label: { Image(systemName: "chevron.left").font(.title3) }
                Spacer()
                Text("Edit").font(.headline)
                Spacer().frame(width: 24)
            }
            .padding(.horizontal).padding(.top, 8)

            Picker("", selection: $tab) {
                ForEach(EditorTab.allCases, id: \.self) { Text($0.rawValue).tag($0) }
            }
            .pickerStyle(.segmented)
            .padding(.horizontal).padding(.bottom, 8)

            // важный момент: создаём только активную вкладку, чтобы не конфликтовали сессии
          VStack {
                if tab == .face {
                    RecordingEditorView(screenURL: url,
                                        onClose: { dismiss() },
                                        onSaved: { out in onExport(out); dismiss() })
                        .id("face")
                } else {
                    CommentaryCaptureView(screenURL: url) { out in onExport(out); dismiss() }
                        .id("voice")
                }
            }
            .ignoresSafeArea()
        }
    }
}

import SwiftUI
import AVFoundation
import AVKit


struct RecordingEditorView: View {
    let screenURL: URL
    var onClose: (() -> Void)? = nil
    var onSaved: ((URL) -> Void)? = nil

    @StateObject private var cam = CameraRecorder()
    @State private var player = AVPlayer()
    @State private var facePos: FacePosition = .topRight
    @State private var counting = false
    @State private var countdown = 3
    @State private var composing = false
    @State private var composedURL: URL?

    var body: some View {
        ZStack {
            VideoPlayerView(url: screenURL).ignoresSafeArea()

            // окно фронталки
            CameraPreviewView(layer: cam.previewLayer)
                .frame(width: 140, height: 88)
                .clipShape(RoundedRectangle(cornerRadius: 12))
                .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(.white.opacity(0.6)))
                .shadow(radius: 8)
                .padding(12)
                .contextMenu {
                    Button("Bottom Right") { facePos = .bottomRight }
                    Button("Bottom Left")  { facePos = .bottomLeft }
                    Button("Top Right")    { facePos = .topRight }
                    Button("Top Left")     { facePos = .topLeft }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: alignment(for: facePos))

            if counting {
                Text("\(countdown)")
                    .font(.system(size: 56, weight: .bold))
                    .padding(28)
                    .background(.ultraThinMaterial, in: Circle())
            }

            VStack {
                HStack {
                    Button { onClose?() } label: {
                        Image(systemName: "chevron.left").font(.title2).padding(8)
                    }
                    .buttonStyle(.plain)
                    Spacer()
                }
                .padding(.horizontal).padding(.top, 8)
                Spacer()

                HStack {
                    Spacer()
                    Button(action: recordTapped) {
                        ZStack {
                            Circle().fill(Color.red).frame(width: 72, height: 72)
                            Image(systemName: cam.isRecording ? "stop.fill" : "record.circle")
                                .foregroundStyle(.white).font(.title)
                        }
                    }
                    .padding(.bottom, 28)
                    Spacer()
                }
            }

            if composing {
                ProgressView("Rendering…")
                    .padding(16)
                    .background(.ultraThinMaterial, in: Capsule())
            }

            if let out = composedURL {
                VStack {
                    Spacer()
                    HStack(spacing: 12) {
                            Label("Share", systemImage: "square.and.arrow.up")
                   

                        Button { onSaved?(out); onClose?() } label: {
                            Text("Save to my recordings and close")
                        }.buttonStyle(.bordered)
                    }
                    .padding(.bottom, 24)
                }
            }
        }
        .onAppear { player = AVPlayer(url: screenURL) }
    }

    private func recordTapped() {
        if cam.isRecording {
            stopAndCompose()
        } else {
            startCountdown()
        }
    }

    private func startCountdown() {
        counting = true; countdown = 3
        Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { t in
            if countdown == 1 { t.invalidate(); counting = false; startRecord() }
            else { countdown -= 1 }
        }
    }

    private func startRecord() {
        cam.start()
        player.seek(to: .zero); player.play()
    }

    private func stopAndCompose() {
        player.pause()
        cam.stop { faceURL in
            composing = true
            VideoComposer.compose(screenURL: screenURL, faceURL: faceURL, position: facePos) { res in
                composing = false
                switch res {
                case .success(let out): composedURL = out
                case .failure(let e): print("compose err:", e)
                }
            }
        }
    }

    private func alignment(for pos: FacePosition) -> Alignment {
        switch pos {
        case .topLeft: .topLeading
        case .topRight: .topTrailing
        case .bottomLeft: .bottomLeading
        case .bottomRight: .bottomTrailing
        }
    }
}

// MARK: - Minimal helpers (если у тебя есть свои — удаляй эти)




import SwiftUI
import AVFoundation

struct CommentaryCaptureView: View {
    let screenURL: URL
    var onFinish: (URL) -> Void

    @State private var recorder: AVAudioRecorder?
    @State private var isRec = false
    @State private var countdown = 3
    @State private var composing = false

    var body: some View {
        ZStack {
            VideoPlayerView(url: screenURL).ignoresSafeArea()

            if countdown > 0 && !isRec {
                Text("\(countdown)")
                    .font(.system(size: 56, weight: .bold))
                    .padding(28)
                    .background(.ultraThinMaterial, in: Circle())
            }

            if composing {
                ProgressView("Rendering…")
                    .padding(16)
                    .background(.ultraThinMaterial, in: Capsule())
            }

            VStack { Spacer()
                Button(action: action) {
                    Label(isRec ? "Stop" : "Record voice", systemImage: isRec ? "stop.fill" : "mic.fill")
                        .padding(12)
                        .background(.ultraThinMaterial, in: Capsule())
                }
                .padding(.bottom, 30)
            }
        }
        .onAppear { startCountdown() }
    }

    private func action() {
        if isRec { stopAndCompose() }
    }

    private func startCountdown() {
        countdown = 3
        Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { t in
            if countdown == 1 { t.invalidate(); startRec() } else { countdown -= 1 }
        }
    }

    private func startRec() {
        let url = RecordingFileManager.shared.newTempURL(name: "voice", ext: "m4a")
        let settings: [String: Any] = [
            AVFormatIDKey: kAudioFormatMPEG4AAC,
            AVSampleRateKey: 44100,
            AVNumberOfChannelsKey: 2,
            AVEncoderBitRateKey: 128000
        ]
        try? AVAudioSession.sharedInstance().setCategory(.playAndRecord, mode: .videoRecording, options: [.defaultToSpeaker])
        try? AVAudioSession.sharedInstance().setActive(true)
        recorder = try? AVAudioRecorder(url: url, settings: settings)
        recorder?.record()
        isRec = true
    }

    private func stopAndCompose() {
        recorder?.stop()
        guard let voice = recorder?.url else { return }
        isRec = false
        composing = true
        VideoComposer.addVoiceover(screenURL: screenURL, voiceURL: voice) { result in
            composing = false
            if case .success(let out) = result { onFinish(out) }
        }
    }
}
