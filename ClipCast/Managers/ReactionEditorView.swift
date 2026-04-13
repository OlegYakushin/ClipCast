//
//  ReactionEditorView.swift
//  ScreenRecorder
//
//  Created by Oleg Yakushin on 27/8/25.
//

import SwiftUI
import AVFoundation
import ReplayKit

enum FaceCorner: CaseIterable {
    case topLeft, topRight, bottomLeft, bottomRight

    var alignment: Alignment {
        switch self {
        case .topLeft: return .topLeading
        case .topRight: return .topTrailing
        case .bottomLeft: return .bottomLeading
        case .bottomRight: return .bottomTrailing
        }
    }
}

struct ReactionEditorView: View {
    let sourceURL: URL
    var onDone: (() -> Void)? = nil
    var onSaved: ((URL, String) -> Void)? = nil
    
    @State private var title: String
    @State private var isFaceCam = false
    @State private var isCommentary = false
    @State private var corner: FaceCorner = .topRight
    @State private var zoomIndex: Int = 0 // 0,1,2
    @State private var isRecording = false
    @State private var countdown: Int? = nil
    @State private var outputURL: URL?
    @State private var showShare = false
    
    private let player = AVPlayer()
    
    init(sourceURL: URL,
         initialTitle: String? = nil,
         onDone: (() -> Void)? = nil,
         onSaved: ((URL, String) -> Void)? = nil) {
        self.sourceURL = sourceURL
        self.onDone = onDone
        self.onSaved = onSaved
        _title = State(initialValue: initialTitle ?? sourceURL.deletingPathExtension().lastPathComponent)
    }
    
    var body: some View {
        ZStack {
            // Фон
            LinearGradient(colors: [.black, .black.opacity(0.8)], startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()
            
            VStack(spacing: 0) {
                // Шапка
                HStack(spacing: 12) {
                    Button { onDone?() } label: { Image(systemName: "chevron.left").font(.title3) }
                    TextField("Title", text: $title)
                        .textFieldStyle(.roundedBorder)
                        .font(.headline)
                    Spacer()
                }
                .padding(.horizontal, 16)
                .padding(.top, 12)
                .padding(.bottom, 8)
                
                // Плеер
                // размер “квадратика” в зависимости от зума
                let side: CGFloat = [96, 132, 168][zoomIndex]
                
                ZStack(alignment: corner.alignment) {
                    PlayerView(player: player)
                        .aspectRatio(9/16, contentMode: .fit)
                        .cornerRadius(12)
                        .padding(.horizontal)
                    
                    if isFaceCam {
                        FaceCamPreview(isEnabled: true, zoomIndex: zoomIndex)
                            .frame(width: 96 * sizeScreen(), height: 96 * sizeScreen())
                            .overlay(RoundedRectangle(cornerRadius: 12).stroke(.white.opacity(0.12), lineWidth: 1))
                            .padding(12)
                    }
                    
                    if let c = countdown {
                        Text("\(c)")
                            .font(.system(size: 80, weight: .bold))
                            .padding(24)
                            .background(Circle().fill(.ultraThinMaterial))
                    }
                }
                
                // Нижняя панель
                controlBar
            }
        }
        .onAppear {
            player.replaceCurrentItem(with: AVPlayerItem(url: sourceURL))
        }
        .sheet(isPresented: $showShare) {
            if let url = outputURL {
                ShareSheet(items: [url])
            }
        }
        .onDisappear { player.pause() }
    }
    
    private var controlBar: some View {
        VStack(spacing: 12) {
            HStack(spacing: 12) {
                // FaceCam toggle
                Toggle(isOn: $isFaceCam) {
                    Label("Face Cam", systemImage: "face.smiling")
                }
                .toggleStyle(PrimaryToggleStyle())
                
    
                Toggle(isOn: $isCommentary) {
                    Label("Commentary", systemImage: "mic.fill")
                }
                .toggleStyle(PrimaryToggleStyle())
                .onChange(of: isCommentary) { newValue in
                    if newValue { isFaceCam = false }
                }
            }
            
            HStack(spacing: 12) {
                Menu {
                    Button("Top Left") { corner = .topLeft }
                    Button("Top Right") { corner = .topRight }
                    Button("Bottom Left") { corner = .bottomLeft }
                    Button("Bottom Right") { corner = .bottomRight }
                } label: {
                    HStack { Image(systemName: "square.grid.2x2"); Text("Position") }
                        .padding(.vertical, 10).padding(.horizontal, 14)
                        .background(RoundedRectangle(cornerRadius: 12).fill(.ultraThinMaterial))
                }
                .disabled(!isFaceCam)
                
                Button {
                    zoomIndex = (zoomIndex + 1) % 3
                } label: {
                    HStack { Image(systemName: "plus.magnifyingglass"); Text("Zoom") }
                        .padding(.vertical, 10).padding(.horizontal, 14)
                        .background(RoundedRectangle(cornerRadius: 12).fill(.ultraThinMaterial))
                }
                .disabled(!isFaceCam)
                
                Spacer()
                
                // Record button
                RecordButton(isRecording: isRecording) {
                    if isRecording {
                        stopRecording()
                    } else {
                        startWithCountdown()
                    }
                }
            }
            
            // После записи
            if let url = outputURL {
                HStack(spacing: 12) {
                    Button {
                        showShare = true
                    } label: {
                        Label("Share", systemImage: "square.and.arrow.up")
                            .frame(width: 360 * sizeScreen())
                    }
                    .buttonStyle(BlueCapsuleButton())
                    
                    Button {
                        // TODO: save to store
                        onSaved?(url, title)
                        onDone?()
                    } label: {
                        Text("Save to My recordings and close")
                            .frame(width: 360 * sizeScreen())
                    }
                    .buttonStyle(GrayCapsuleButton())
                }
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(LinearGradient(colors: [.black.opacity(0.0), .black.opacity(0.6)], startPoint: .top, endPoint: .bottom).ignoresSafeArea(edges: .bottom))
    }
    
    // MARK: - Recording
    
    private let capture = ScreenCaptureWriter()
    
    private func startWithCountdown() {
        // подготовка ReplayKit: микрофон включаем всегда, камера — по флагу
        RPScreenRecorder.shared().isMicrophoneEnabled = true
        RPScreenRecorder.shared().isCameraEnabled = isFaceCam
        
        var c = 3
        countdown = c
        Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { t in
            c -= 1
            if c <= 0 {
                t.invalidate()
                withAnimation { countdown = nil }
                startRecording()
            } else {
                withAnimation { countdown = c }
            }
        }
    }
    
    private func prepareAudioSession() {
        let s = AVAudioSession.sharedInstance()
        // одновременное воспроизведение видео + запись микрофона
        try? s.setCategory(.playAndRecord,
                           mode: .videoRecording,
                           options: [.defaultToSpeaker, .allowBluetooth, .allowBluetoothA2DP, .mixWithOthers])
        try? s.setActive(true, options: [])
    }
    
    private func restoreAudioSession() {
        let s = AVAudioSession.sharedInstance()
        // вернём «обычный» режим после записи
        try? s.setCategory(.playback, mode: .default, options: [.mixWithOthers])
        try? s.setActive(true, options: [.notifyOthersOnDeactivation])
    }
    
    private func startRecording() {
        prepareAudioSession()
        
        // НЕ запускаем плеер заранее — он уйдёт на паузу при конфиге сессии.
        do {
            try capture.start { err in
                if let err { print("Capture start error:", err); return }
                // всё ок — теперь запускаем видео
                player.seek(to: .zero)
                
                // эхо: можно приглушить (или убрать, если хочешь звук видео в записи):
                player.isMuted = false        // если нужно слышать видео — false
                player.volume = 0.4           // приглушим до 40%, чтобы микрофон не задувался
                
                player.play()
                withAnimation { isRecording = true }
            }
        } catch {
            print("Capture start throw:", error)
        }
    }
    
    private func stopRecording() {
        guard capture.state == .running else {
            print("Stop ignored — not running")
            return
        }
        player.pause()
        capture.stop { result in
            switch result {
            case .success(let url):
                DispatchQueue.main.async {
                    withAnimation { isRecording = false }
                    outputURL = url
                }
            case .failure(let e):
                print("stopCapture error:", e)
                DispatchQueue.main.async { isRecording = false }
            }
        }
    }
}
import AVFoundation
import SwiftUI

struct FaceCamPreview: UIViewRepresentable {
    let isEnabled: Bool
    let zoomIndex: Int        // 0,1,2
    let cornerRadius: CGFloat = 12

    func makeUIView(context: Context) -> PreviewView {
        let v = PreviewView()
        v.layer.cornerRadius = cornerRadius
        v.clipsToBounds = true
        v.videoPreviewLayer.videoGravity = .resizeAspectFill
        return v
    }

    func updateUIView(_ view: PreviewView, context: Context) {
        if isEnabled {
            context.coordinator.startIfNeeded(previewLayer: view.videoPreviewLayer)
            context.coordinator.apply(zoomIndex: zoomIndex)
        } else {
            context.coordinator.stop()
        }
    }

    func makeCoordinator() -> Coordinator { Coordinator() }

    final class Coordinator {
        private let session = AVCaptureSession()
        private let queue = DispatchQueue(label: "facecam.session")
        private var device: AVCaptureDevice?
        private var input: AVCaptureDeviceInput?
        private weak var attachedLayer: AVCaptureVideoPreviewLayer?

        func startIfNeeded(previewLayer: AVCaptureVideoPreviewLayer) {
            // Уже запущено и слой тот же — ничего не делаем
            if session.isRunning, attachedLayer === previewLayer { return }

            queue.async {
                if self.device == nil {
                    self.configureSession()
                }
                // Подцепляем слой к нашей сессии
                DispatchQueue.main.async {
                    previewLayer.session = self.session
                    previewLayer.connection?.videoOrientation = .portrait
                    previewLayer.connection?.automaticallyAdjustsVideoMirroring = false
                    previewLayer.connection?.isVideoMirrored = true  // фронт-камера = зеркало
                    self.attachedLayer = previewLayer
                }
                if !self.session.isRunning {
                    self.session.startRunning()
                }
            }
        }

        func stop() {
            queue.async {
                if self.session.isRunning { self.session.stopRunning() }
                self.attachedLayer?.session = nil
            }
        }

        private func configureSession() {
            session.beginConfiguration()
            session.sessionPreset = .high

            guard let dev = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .front),
                  let inp = try? AVCaptureDeviceInput(device: dev),
                  session.canAddInput(inp)
            else {
                session.commitConfiguration()
                return
            }

            session.addInput(inp)
            device = dev
            input = inp
            session.commitConfiguration()
        }

        func apply(zoomIndex: Int) {
            guard let dev = device else { return }
            let steps: [CGFloat] = [1.0, 1.5, 2.0]
            let target = min(steps[max(0, min(2, zoomIndex))], dev.activeFormat.videoMaxZoomFactor)
            queue.async {
                do {
                    try dev.lockForConfiguration()
                    dev.videoZoomFactor = target
                    dev.unlockForConfiguration()
                } catch { /* ignore */ }
            }
        }
    }

    /// Хост-вью для превью-слоя камеры
    final class PreviewView: UIView {
        override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }
        var videoPreviewLayer: AVCaptureVideoPreviewLayer { layer as! AVCaptureVideoPreviewLayer }
    }
}
