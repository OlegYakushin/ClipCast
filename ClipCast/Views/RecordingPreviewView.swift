//
//  RecordingPreviewView.swift
//  ScreenRecorder
//
//  Created by Oleg Yakushin on 27/8/25.
//

import SwiftUI
import AVFoundation
import AVKit

private enum RecMode { case preview, face, commentary }

struct RecordingPreviewView: View {
    @State private var showCornerSheet = false
    @State private var startedAt: Date?
    @State private var tickTimer: Timer?
    // rename alert
    @State private var renameText = ""
    @State private var renameAlert: TextFieldAlert? = nil
    @EnvironmentObject var store: RecordingStore
    let url: URL
    var onBack: (() -> Void)? = nil
    var onRenamed: ((URL) -> Void)? = nil
    var onDeleted: ((URL) -> Void)? = nil

    @Environment(\.presentationMode) private var presentationMode
    @State private var statusObs: NSKeyValueObservation?

    // Player
    private let player = AVPlayer()
    @StateObject private var timeObs = PlayerTimeObserver()

    // UI
    @State private var controlsVisible = true
    @State private var isMuted = false
    @State private var showOptions = false
    @State private var askDelete = false
    @State private var showShare = false

    // File
    @State private var currentURL: URL

    // Rename inline (оставил как у тебя)
    @State private var isEditingName = false
    @State private var editNameText = ""
    @FocusState private var nameFieldFocused: Bool


    @State private var mode: RecMode = .preview
    @State private var isRecording = false
    @State private var countdown: Int? = nil
    @State private var elapsed: TimeInterval = 0
    @State private var outputURL: URL? = nil

    // FaceCam
    @StateObject private var faceCam = FaceCamController()
    @State private var corner: FaceCorner = .topLeft
    @State private var zoomIndex = 0

    // Commentary
    @State private var audioRecorder: AVAudioRecorder?

    init(url: URL,
         onBack: (() -> Void)? = nil,
         onRenamed: ((URL) -> Void)? = nil,
         onDeleted: ((URL) -> Void)? = nil) {
        self.url = url
        self._currentURL = State(initialValue: url)
        self.onBack = onBack
        self.onRenamed = onRenamed
        self.onDeleted = onDeleted
    }

    var body: some View {
        ZStack {
            if UIScreen.main.bounds.width == 375 {
                Image("backgroundImage")
                    .resizable()
                    .ignoresSafeArea()
            } else {
                Image("backgroundImage")
                    .resizable()
                    .scaledToFill()
                    .ignoresSafeArea()
            }

            VStack(spacing: 12) {
                // HEADER
                HStack(spacing: 12) {
                    Button {
                        presentationMode.wrappedValue.dismiss(); onBack?()
                    } label: {
                        Image("backButton").resizable()
                            .frame(width: 24 * sizeScreen(), height: 24 * sizeScreen())
                    }
                    Group {
                        if isRecording {
                            Text(timerText(elapsed))
                                .font(.custom("Poppins-Light", size: 24 * sizeScreen()))
                                .monospacedDigit()
                                .frame(maxWidth: .infinity)
                                .foregroundStyle(.white)
                        } else {
                            Text(displayName(for: currentURL))
                                .foregroundStyle(.white)
                                .font(.custom("Poppins-Light", size: 24 * sizeScreen()))
                                .lineLimit(1)
                                .frame(maxWidth: .infinity, alignment: .center)
                        }
                    }
                    if isEditingName {
                        HStack(spacing: 10) {
                            Button(role: .cancel) { cancelRename() } label: { Image(systemName: "xmark.circle.fill").font(.title3) }
                            Button { saveRename() } label: { Image(systemName: "checkmark.circle.fill").font(.title3) }
                        }.foregroundStyle(.white)
                    } else if mode == .preview && !isRecording {
                        Button { showOptions = true } label: {
                            Image(systemName: "ellipsis").rotationEffect(.degrees(90)).font(.title3).foregroundStyle(.white)
                        }
                    } else { Color.clear.frame(width: 24, height: 24) }
                }
                .padding(.horizontal, 16)
                .padding(.top, 30 * sizeScreen())

                // PLAYER CARD
                ZStack(alignment: .center) {
                    RoundedRectangle(cornerRadius: 22).fill(Color.black.opacity(0.6))
                        .overlay(
                            ZStack {
                                PlayerView(player: player)
                                    .clipShape(RoundedRectangle(cornerRadius: 22))
                                    .contentShape(Rectangle())
                                    .onTapGesture {
                                        if mode == .preview { withAnimation { controlsVisible.toggle() } }
                                    }

                                if mode == .preview && controlsVisible && !isRecording {
                                    VideoControlsOverlay(
                                        player: player,
                                        isVisible: $controlsVisible,
                                        isMuted: $isMuted,
                                        onMore: { showOptions = true }
                                    )
                                }

                                if let c = countdown {
                                    Circle().fill(.ultraThinMaterial).frame(width: 88, height: 88)
                                        .overlay(Text("\(c)").font(.system(size: 46, weight: .bold)).foregroundStyle(.red))
                                }
                            }
                        )
                        .overlay(RoundedRectangle(cornerRadius: 22).stroke(.white.opacity(0.08), lineWidth: 1))
                        .frame(width: 360 * sizeScreen(), height: 532 * sizeScreen())
                        .padding(.horizontal, 16)

                  
                    if mode == .face {
                        ZStack(alignment: corner.alignment) {
                            Color.clear
                            let side: CGFloat = [96, 132, 168][zoomIndex]
                            FaceCamPreviewView(session: faceCam.session)
                                .frame(width: side, height: side)
                                .clipShape(RoundedRectangle(cornerRadius: 12))
                                .overlay(RoundedRectangle(cornerRadius: 12).stroke(.white.opacity(0.1), lineWidth: 1))
                                .padding(24)
                        }
                        .frame(width: 360 * sizeScreen(), height: 532 * sizeScreen())
                    }
                }

                // BOTTOM CONTROLS (по макетам)
                switch mode {
                case .preview:
                    Image("controls")
                        .resizable()
                        .frame(width: 392 * sizeScreen(), height: 208 * sizeScreen())
                        .overlay(
                            VStack {
                                // Share
                                Button {
                                    showShare = true
                                } label: {
                                    Image("shareOver").resizable()
                                        .frame(width: 344 * sizeScreen(), height: 48 * sizeScreen())
                                }

                                HStack {
                                    Button {
                                        mode = .face
                                        faceCam.startPreview()
                                        controlsVisible = false
                                    } label: {
                                        Image("faceCam").resizable()
                                            .frame(width: 168 * sizeScreen(), height: 56 * sizeScreen())
                                    }
                                    Button {
                                        mode = .commentary
                                        controlsVisible = false
                                    } label: {
                                        Image("comIcon").resizable()
                                            .frame(width: 168 * sizeScreen(), height: 56 * sizeScreen())
                                    }
                                }
                                Spacer()
                            }
                            .padding(.top)
                        )

                case .face:
                    if let out = outputURL {
                        Image("controls")
                            .resizable()
                            .frame(width: 392 * sizeScreen(), height: 208 * sizeScreen())
                            .overlay(
                                VStack(spacing: 12) {
                                    Button { showShare = true } label: {
                                        HStack { Image(systemName: "square.and.arrow.up"); Text("Share").fontWeight(.semibold) }
                                            .frame(width: 360 * sizeScreen()).padding(.vertical, 14)
                                            .background(Capsule().fill(Color.blue)).foregroundStyle(.white)
                                    }
                                    Button {
                                      
        
                                        saveToStore(out)
                                           outputURL = nil
                                           mode = .preview
                                    } label: {
                                        Text("Save to my recordings and close").fontWeight(.semibold)
                                            .frame(width: 360 * sizeScreen()).padding(.vertical, 14)
                                            .background(Capsule().fill(.white.opacity(0.08))).foregroundStyle(.white)
                                    }
                                }
                                )
                            
                    } else {
                        Image("controls")
                            .resizable()
                            .frame(width: 392 * sizeScreen(), height: 208 * sizeScreen())
                            .overlay(
                                HStack(spacing: 28) {
                                    Button { showCornerSheet = true } label: {
                                        Image("cameraPos")
                                            .resizable()
                                            .frame(width: 56 * sizeScreen(), height: 56 * sizeScreen())
                                    }
                                    Spacer()
                                    Button { isRecording ? stopRecording() : startCountdownAndRecord() } label: {
                                        
                                        if isRecording {
                                            Image("recon")
                                                .resizable()
                                                .frame(width: 72 * sizeScreen(), height: 72 * sizeScreen())
                                        }else{
                                            Image("recICon")
                                                .resizable()
                                                .frame(width: 72 * sizeScreen(), height: 72 * sizeScreen())
                                            
                                        }
                                    }
                                    Spacer()
                                    Button { zoomIndex = (zoomIndex + 1) % 3 } label: {
                                        Image("cameraZoom")
                                            .resizable()
                                            .frame(width: 56 * sizeScreen(), height: 56 * sizeScreen())
                                    }
                                }
                                    .padding(.horizontal, 50 * sizeScreen())
                                    .padding(.vertical, 16)
                            )
                    }
                case .commentary:
                    if let out = outputURL {
                        Image("controls")
                            .resizable()
                            .frame(width: 392 * sizeScreen(), height: 208 * sizeScreen())
                            .overlay(
                                VStack(spacing: 12) {
                                    Button { showShare = true } label: {
                                        HStack { Image(systemName: "square.and.arrow.up"); Text("Share").fontWeight(.semibold) }
                                            .frame(width: 360 * sizeScreen()).padding(.vertical, 14)
                                            .background(Capsule().fill(Color.blue)).foregroundStyle(.white)
                                    }
                                    Button {
                                      
                                        saveToStore(out)
                                        outputURL = nil
                                        mode = .preview
                                    } label: {
                                        Text("Save to my recordings and close").fontWeight(.semibold)
                                            .frame(width: 360 * sizeScreen()).padding(.vertical, 14)
                                            .background(Capsule().fill(.white.opacity(0.08))).foregroundStyle(.white)
                                    }
                                }
                                )
                            
                    } else {
                        Image("controls")
                            .resizable()
                            .frame(width: 392 * sizeScreen(), height: 208 * sizeScreen())
                            .overlay(
                                
                                Button { isRecording ? stopRecording() : startCountdownAndRecord() } label: {
                                    ZStack {
                                        if isRecording {
                                            Image("recon")
                                                .resizable()
                                                .frame(width: 72 * sizeScreen(), height: 72 * sizeScreen())
                                        }else{
                                            Image("recICon")
                                                .resizable()
                                                .frame(width: 72 * sizeScreen(), height: 72 * sizeScreen())
                                            
                                        }
                                    }
                                }
                                
                                    .padding(.vertical, 16)
                            )
                    }
                }
            }
        }
        .confirmationDialog("Video options", isPresented: $showOptions, titleVisibility: .visible) {
            Button("Rename video") {
                renameText = displayName(for: currentURL)
                renameAlert = TextFieldAlert(
                    title: "Rename video",
                    message: nil,
                    text: $renameText,
                    onSave: { rename(to: renameText)
                        presentationMode.wrappedValue.dismiss()
                    }
                )
            }
            Button("Delete video", role: .destructive) { askDelete = true }
            Button("Cancel", role: .cancel) { }
        }
        .alert("Delete this video?", isPresented: $askDelete) {
            Button("Delete", role: .destructive) { deleteCurrent() }
            Button("Cancel", role: .cancel) { }
        } message: { Text(displayName(for: currentURL)) }
        .sheet(isPresented: $showShare) { ShareSheet(items: [currentURL]) }
        .textFieldAlert($renameAlert)
        .onAppear {
            preparePlaybackSession()           // ← добавь это
            loadItem(url: currentURL)
            timeObs.bind(player: player)
        }
        .confirmationDialog("Face camera position", isPresented: $showCornerSheet, titleVisibility: .visible) {
            Button("Bottom Right") { corner = .bottomRight }
            Button("Bottom Left")  { corner = .bottomLeft }
            Button("Top Right")    { corner = .topRight }
            Button("Top Left")     { corner = .topLeft }
            Button("Cancel", role: .cancel) { }
        }
        .onDisappear {
            statusObs?.invalidate(); statusObs = nil
            player.pause()
            faceCam.stopPreview()
            stopTicker()
            try? AVAudioSession.sharedInstance().setActive(false, options: [.notifyOthersOnDeactivation]) // ← добавь
        }
        .onChange(of: currentURL) { loadItem(url: $0) }
        
    }
    private func rename(to base: String) {
        let newBase = base.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !newBase.isEmpty else { return }

        let old = currentURL
        let dir = old.deletingLastPathComponent()
        let ext = old.pathExtension

        var dst = dir.appendingPathComponent(newBase).appendingPathExtension(ext)
        var i = 1
        while FileManager.default.fileExists(atPath: dst.path) {
            dst = dir.appendingPathComponent("\(newBase) (\(i))").appendingPathExtension(ext)
            i += 1
        }

        do {
            try FileManager.default.moveItem(at: old, to: dst)
            currentURL = dst
            store.reload()              // или store.renamed(from:old, to:dst) если сделал
            onRenamed?(dst)
            loadItem(url: dst)
        } catch {
            print("rename error:", error)
        }
    }
    private func startTicker() {
        startedAt = Date()
        tickTimer?.invalidate()
        let t = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { _ in
            if let s = startedAt {
                elapsed = Date().timeIntervalSince(s)
            }
        }
        RunLoop.main.add(t, forMode: .common)   // чтобы не замирал при жестах/листа/скролле
        tickTimer = t
    }

    private func stopTicker() {
        tickTimer?.invalidate()
        tickTimer = nil
        startedAt = nil
    }
    private func saveToStore(_ source: URL) {
        let fm = FileManager.default
        let dir = RecordingFileManager.shared.documentsDir

        // имя берём от текущего видео + помечаем как финальный
        let base = displayName(for: currentURL)
        var dst = dir.appendingPathComponent("\(base)_final").appendingPathExtension("mp4")

        // если файл с таким именем уже есть — добавим суффикс (1), (2), ...
        var idx = 1
        while fm.fileExists(atPath: dst.path) {
            dst = dir.appendingPathComponent("\(base)_final (\(idx))").appendingPathExtension("mp4")
            idx += 1
        }

        do {
            // копируем результат в библиотеку
            try fm.copyItem(at: source, to: dst)

            // моментально добавляем элемент в стор (чтобы не ждать reload)
            let item = RecordingItem(
                createdAt: Date(),
                screenURL: dst,      // в нашей модели screenURL указывает на сам файл
                faceURL: nil,
                composedURL: dst     // помечаем как итоговый
            )
            store.add(item)

            // по макету — закрываем экран
            presentationMode.wrappedValue.dismiss()
            onBack?()
        } catch {
            print("saveToStore error:", error)
        }
    }

    // MARK: - Recording flow
    private func preparePlaybackSession() {
        let s = AVAudioSession.sharedInstance()
        do {
            try s.setCategory(.playback, mode: .moviePlayback, options: [.duckOthers])
            try s.setActive(true, options: [])
        } catch {
            print("AudioSession playback error:", error)
        }
    }
    private func startCountdownAndRecord() {
        var c = 3
        countdown = c
        Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { t in
            c -= 1
            if c <= 0 {
                t.invalidate()
                withAnimation { countdown = nil }
                startRecording()
            } else { withAnimation { countdown = c } }
        }
    }

    private func prepareAudioSession() {
        let s = AVAudioSession.sharedInstance()
        try? s.setCategory(.playAndRecord, mode: .videoRecording,
                           options: [.defaultToSpeaker, .allowBluetooth, .allowBluetoothA2DP, .mixWithOthers])
        try? s.setActive(true)
    }

    private func startRecording() {
        elapsed = 0
        // старт оригинального видео с начала (без системных контролов)
        player.seek(to: .zero)
        player.volume = (mode == .commentary) ? 0.35 : 0.4
        player.isMuted = false
        player.play()

        switch mode {
        case .face:
            prepareAudioSession()
            faceCam.startRecording { err in
                if let err { print("face start error:", err); return }
                withAnimation { isRecording = true }
                startTicker()
            }
        case .commentary:
            prepareAudioSession()
            startAudioOnly()
            withAnimation { isRecording = true }
            startTicker()
        case .preview: break
        }
    }

    private func stopRecording() {
        player.pause()
        stopTicker()
        switch mode {
        case .face:
            faceCam.stopRecording { res in
                switch res {
                case .failure(let e):
                    print("face stop error:", e); withAnimation { isRecording = false }
                case .success(let faceURL):
                    VideoPipComposer.compose(
                        backgroundURL: currentURL,
                        faceURL: faceURL,
                        corner: corner,
                        zoomIndex: zoomIndex,
                        bgVolume: 0.35, voiceVolume: 1.0
                    ) { outRes in
                        withAnimation { isRecording = false }
                        switch outRes {
                        case .success(let out): outputURL = out
                        case .failure(let e): print("compose error:", e)
                        }
                    }
                }
            }
        case .commentary:
            stopAudioOnly { voiceURL in
                guard let voiceURL else { withAnimation { isRecording = false }; return }
                AudioOverComposer.compose(backgroundURL: currentURL,
                                          voiceURL: voiceURL,
                                          bgVolume: 0.35, voiceVolume: 1.0) { res in
                    withAnimation { isRecording = false }
                    switch res {
                    case .success(let out):
                        print("[COMMENTARY] composed:", out.lastPathComponent)
                        
                        // анти-«старый файл»
                        let a = AVURLAsset(url: out)
                        print("[COMMENTARY] out tracks v:\(a.tracks(withMediaType: .video).count) a:\(a.tracks(withMediaType: .audio).count) dur:", CMTimeGetSeconds(a.duration))
                        
                        
                        self.outputURL = out
                        self.currentURL = out
                        
                        self.player.replaceCurrentItem(with: nil)
                        let item = AVPlayerItem(url: out)
                        self.player.replaceCurrentItem(with: item)
                        self.player.seek(to: .zero)
                        self.player.play(); self.player.pause()
                        
                    case .failure(let e):
                        print("audio compose error:", e)
                    }
                }
            }
        case .preview: break
        }
    }

    // MARK: - Audio-only (commentary)

    private func startAudioOnly() {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("voice_\(UUID().uuidString).m4a")
        let settings: [String: Any] = [
            AVFormatIDKey: kAudioFormatMPEG4AAC,
            AVSampleRateKey: 44100,
            AVNumberOfChannelsKey: 1,
            AVEncoderBitRateKey: 128_000
        ]
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playAndRecord,
                                    mode: .spokenAudio,
                                    options: [.defaultToSpeaker, .mixWithOthers])
            try session.setActive(true)

            audioRecorder = try AVAudioRecorder(url: url, settings: settings)
            guard let rec = audioRecorder else { print("[AudioOnly] recorder=nil"); return }

            rec.isMeteringEnabled = true
            if rec.prepareToRecord(), rec.record() {
                print("[AudioOnly] REC START at:", url.lastPathComponent,
                      "| category:", session.category, "mode:", session.mode)
                // Пингуем уровни раз в 0.5с — увидишь, «дышит» ли микрофон
                Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { t in
                    if rec.isRecording {
                        rec.updateMeters()
                        let avg = rec.averagePower(forChannel: 0) // ~ -160...0 dBFS
                        let peak = rec.peakPower(forChannel: 0)
                        print(String(format: "[AudioOnly] level avg=%.1f dB, peak=%.1f dB", avg, peak))
                    } else { t.invalidate() }
                }
            } else {
                print("[AudioOnly] record()=false | prepare=\(rec.prepareToRecord())")
            }
        } catch {
            print("[AudioOnly] start error:", error)
        }
    }

    private func stopAudioOnly(completion: @escaping (URL?) -> Void) {
        audioRecorder?.stop()
        let url = audioRecorder?.url
        audioRecorder = nil
        
        completion(url)
    }

    // MARK: - Player load

    private func loadItem(url: URL) {
        let item = AVPlayerItem(url: url)
        player.replaceCurrentItem(with: item)
        player.actionAtItemEnd = .pause
        player.isMuted = isMuted
        statusObs?.invalidate()
        statusObs = item.observe(\.status, options: [.initial, .new]) { item, _ in
            if item.status == .readyToPlay {
                DispatchQueue.main.async {
                    self.player.seek(to: .zero, toleranceBefore: .zero, toleranceAfter: .zero) { _ in
                        self.player.play(); self.player.pause()
                    }
                }
            }
        }
    }

    // MARK: - Utils / UI bits

    private func timerText(_ t: TimeInterval) -> String {
        let ti = Int(t); let h = ti/3600, m = (ti%3600)/60, s = ti%60
        return String(format: "%02d:%02d:%02d", h,m,s)
    }
    private func displayName(for url: URL) -> String {
        let n = url.deletingPathExtension().lastPathComponent
        return n.isEmpty ? "Recording" : n
    }
    private func cycleCorner() {
        switch corner {
        case .topLeft: corner = .topRight
        case .topRight: corner = .bottomRight
        case .bottomRight: corner = .bottomLeft
        case .bottomLeft: corner = .topLeft
        }
    }

    @ViewBuilder
    private func resultPanel(fileURL: URL) -> some View {
        VStack {
            Spacer()
            // иконка посередине
            Image(systemName: "film").font(.system(size: 44, weight: .semibold))
                .foregroundStyle(.white.opacity(0.7)).padding(.bottom, 8)

            VStack(spacing: 12) {
                Button { showShare = true } label: {
                    HStack { Image(systemName: "square.and.arrow.up"); Text("Share").fontWeight(.semibold) }
                        .frame(width: 360 * sizeScreen()).padding(.vertical, 14)
                        .background(Capsule().fill(Color.blue)).foregroundStyle(.white)
                }
                Button {
                    onRenamed?(fileURL)
                    outputURL = nil
                    mode = .preview
                } label: {
                    Text("Save to my recordings and close").fontWeight(.semibold)
                        .frame(width: 360 * sizeScreen()).padding(.vertical, 14)
                        .background(Capsule().fill(.white.opacity(0.08))).foregroundStyle(.white)
                }
            }
            .padding(16)
            .background(RoundedRectangle(cornerRadius: 28).fill(.ultraThinMaterial))
            .padding(.horizontal, 16)
            .padding(.bottom, 12)
        }
        .ignoresSafeArea(edges: .bottom)
        .sheet(isPresented: $showShare) { ShareSheet(items: [fileURL]) }
    }

    private func cancelRename() { withAnimation { isEditingName = false; nameFieldFocused = false } }
    private func saveRename() {
        let base = editNameText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !base.isEmpty else { cancelRename(); return }
        let dir = currentURL.deletingLastPathComponent(), ext = currentURL.pathExtension
        var dst = dir.appendingPathComponent(base).appendingPathExtension(ext)
        var i = 1
        while FileManager.default.fileExists(atPath: dst.path) {
            dst = dir.appendingPathComponent("\(base) (\(i))").appendingPathExtension(ext); i += 1
        }
        do { try FileManager.default.moveItem(at: currentURL, to: dst); currentURL = dst; onRenamed?(dst) }
        catch { print("rename error:", error) }
        cancelRename()
    }
    private func deleteCurrent() {
        try? FileManager.default.removeItem(at: currentURL)
        onDeleted?(currentURL)
        presentationMode.wrappedValue.dismiss(); onBack?()
    }
}

struct SmallIconButton: View {
    let system: String
    var isOn: Bool = true
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: system)
                .font(.system(size: 16, weight: .semibold))
                .padding(8)
                .background(RoundedRectangle(cornerRadius: 10).fill(.ultraThinMaterial))
        }
        .buttonStyle(.plain)
        .opacity(isOn ? 1 : 0.7)
    }
}

struct RoundGlyphButton: View {
    let system: String
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            Image(systemName: system)
                .font(.system(size: 18, weight: .semibold))
                .frame(width: 48, height: 48)
                .background(Circle().fill(.ultraThinMaterial))
        }
        .buttonStyle(.plain)
    }
}

struct RoundPlayButton: View {
    let isPlaying: Bool
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            Image(systemName: isPlaying ? "pause.fill" : "play.fill")
                .font(.system(size: 22, weight: .bold))
                .frame(width: 66, height: 66)
                .background(Circle().fill(.ultraThinMaterial))
        }
        .buttonStyle(.plain)
    }
}

struct PillToggle: View {
    @Binding var isOn: Bool
    let system: String
    let title: String

    var body: some View {
        Button { isOn.toggle() } label: {
            HStack(spacing: 8) {
                Image(systemName: system)
                Text(title)
                    .fontWeight(.semibold)
            }
            .padding(.vertical, 12)
            .padding(.horizontal, 16)
            .background(
                Capsule().fill(.white.opacity(0.06))
            )
            .overlay(
                Capsule().stroke(.white.opacity(0.1), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
        .foregroundStyle(.white.opacity(isOn ? 1 : 0.7))
    }
}


final class PlayerTimeObserver: ObservableObject {
    @Published var duration: Double = 0
    @Published var current: Double = 0

    private var timeObserver: Any?
    private var itemObs: NSKeyValueObservation?
    private weak var player: AVPlayer?

    func bind(player: AVPlayer) {
        self.player = player

        // обновляем длительность при готовности item
        itemObs = player.currentItem?.observe(\.status, options: [.initial, .new]) { [weak self] item, _ in
            guard let self = self else { return }
            if item.status == .readyToPlay {
                let secs = CMTimeGetSeconds(item.asset.duration)
                self.duration = secs.isFinite ? secs : 0
            }
        }

        // тиканье времени
        timeObserver = player.addPeriodicTimeObserver(forInterval: CMTime(seconds: 0.2, preferredTimescale: 600),
                                                      queue: .main) { [weak self] t in
            guard let self = self else { return }
            let seconds = CMTimeGetSeconds(t)
            self.current = seconds
            if let item = player.currentItem {
                let secs = CMTimeGetSeconds(item.duration)
                self.duration = secs.isFinite ? secs : self.duration
            }
        }
    }

    deinit {
        if let player, let obs = timeObserver {
            player.removeTimeObserver(obs)
        }
    }

    var currentText: String {
        secondsToClock(current)
    }

    var remainingText: String {
        let rem = max(duration - current, 0)
        return "-\(secondsToClock(rem))"
    }

    private func secondsToClock(_ s: Double) -> String {
        guard s.isFinite else { return "0:00" }
        let ti = Int(s.rounded())
        let m = ti / 60
        let sec = ti % 60
        return String(format: "%d:%02d", m, sec)
    }
}

enum AudioOverComposer {
    static func compose(backgroundURL: URL,
                        voiceURL: URL,
                        bgVolume: Float,
                        voiceVolume: Float,
                        completion: @escaping (Result<URL, Error>) -> Void) {

        let bgAsset = AVURLAsset(url: backgroundURL)
        let voiceAsset = AVURLAsset(url: voiceURL)
        let keys = ["tracks","duration","preferredTransform"]

        bgAsset.loadValuesAsynchronously(forKeys: keys)
        voiceAsset.loadValuesAsynchronously(forKeys: keys) {
            func statusOK(_ asset: AVURLAsset, _ key: String) -> Bool {
                var err: NSError?
                return asset.statusOfValue(forKey: key, error: &err) == .loaded
            }
            guard statusOK(bgAsset, "tracks"), statusOK(voiceAsset, "tracks") else {
                return DispatchQueue.main.async {
                    completion(.failure(NSError(domain: "AudioOverComposer", code: -10, userInfo: [NSLocalizedDescriptionKey:"Tracks not loaded"])))
                }
            }
            guard let bgVideo = bgAsset.tracks(withMediaType: .video).first else {
                return DispatchQueue.main.async {
                    completion(.failure(NSError(domain: "AudioOverComposer", code: -11, userInfo: [NSLocalizedDescriptionKey:"No bg video track"])))
                }
            }
            guard let voiceTrack = voiceAsset.tracks(withMediaType: .audio).first else {
                return DispatchQueue.main.async {
                    completion(.failure(NSError(domain: "AudioOverComposer", code: -12, userInfo: [NSLocalizedDescriptionKey:"No voice audio track"])))
                }
            }

            let duration = CMTimeMinimum(bgAsset.duration, voiceAsset.duration)

            let comp = AVMutableComposition()
            guard let compVideo = comp.addMutableTrack(withMediaType: .video, preferredTrackID: kCMPersistentTrackID_Invalid) else {
                return DispatchQueue.main.async {
                    completion(.failure(NSError(domain: "AudioOverComposer", code: -13, userInfo: [NSLocalizedDescriptionKey:"Can't add video track"])))
                }
            }
            try? compVideo.insertTimeRange(CMTimeRange(start: .zero, duration: duration), of: bgVideo, at: .zero)

            var audioParams: [AVMutableAudioMixInputParameters] = []

            if let bgAudio = bgAsset.tracks(withMediaType: .audio).first,
               let compBgAudio = comp.addMutableTrack(withMediaType: .audio, preferredTrackID: kCMPersistentTrackID_Invalid) {
                try? compBgAudio.insertTimeRange(CMTimeRange(start: .zero, duration: duration), of: bgAudio, at: .zero)
                let p = AVMutableAudioMixInputParameters(track: compBgAudio)
                p.setVolume(bgVolume, at: .zero)
                audioParams.append(p)
            }

            if let compVoice = comp.addMutableTrack(withMediaType: .audio, preferredTrackID: kCMPersistentTrackID_Invalid) {
                try? compVoice.insertTimeRange(CMTimeRange(start: .zero, duration: duration), of: voiceTrack, at: .zero)
                let p = AVMutableAudioMixInputParameters(track: compVoice)
                p.setVolume(voiceVolume, at: .zero)
                audioParams.append(p)
            }

            let audioMix = AVMutableAudioMix()
            audioMix.inputParameters = audioParams

            // Видео-композиция с трансформом и корректным размером
            let instruction = AVMutableVideoCompositionInstruction()
            instruction.timeRange = CMTimeRange(start: .zero, duration: duration)
            let layer = AVMutableVideoCompositionLayerInstruction(assetTrack: compVideo)
            layer.setTransform(bgVideo.preferredTransform, at: .zero)
            instruction.layerInstructions = [layer]

            let videoComp = AVMutableVideoComposition()
            videoComp.instructions = [instruction]
            videoComp.frameDuration = CMTime(value: 1, timescale: 30)
            let natural = bgVideo.naturalSize.applying(bgVideo.preferredTransform)
            videoComp.renderSize = CGSize(width: abs(natural.width), height: abs(natural.height))
            videoComp.sourceTrackIDForFrameTiming = compVideo.trackID

            let out = FileManager.default.temporaryDirectory
                .appendingPathComponent("commentary_\(UUID().uuidString)").appendingPathExtension("mp4")
            try? FileManager.default.removeItem(at: out)

            guard let exporter = AVAssetExportSession(asset: comp, presetName: AVAssetExportPresetHighestQuality) else {
                return DispatchQueue.main.async {
                    completion(.failure(NSError(domain: "AudioOverComposer", code: -14, userInfo: [NSLocalizedDescriptionKey:"No exporter"])))
                }
            }
            exporter.outputURL = out
            exporter.outputFileType = .mp4
            exporter.audioMix = audioMix
            exporter.videoComposition = videoComp
            exporter.timeRange = CMTimeRange(start: .zero, duration: duration)
            exporter.shouldOptimizeForNetworkUse = true

            exporter.exportAsynchronously {
                DispatchQueue.main.async {
                    switch exporter.status {
                    case .completed:
                        completion(.success(out))
                    case .failed, .cancelled:
                        completion(.failure(exporter.error ?? NSError(domain: "AudioOverComposer", code: -15, userInfo: [NSLocalizedDescriptionKey:"Export failed"])))
                    default:
                        break
                    }
                }
            }
        }
    }
}

import UIKit
import SwiftUI

struct TextFieldAlert {
    let title: String
    let message: String?
    var text: Binding<String>
    let onSave: () -> Void
}

private struct TextFieldAlertPresenter: UIViewControllerRepresentable {
    @Binding var alert: TextFieldAlert?

    func makeUIViewController(context: Context) -> UIViewController { UIViewController() }

    func updateUIViewController(_ uiViewController: UIViewController, context: Context) {
        guard let alert = alert, uiViewController.presentedViewController == nil else { return }

        let ac = UIAlertController(title: alert.title, message: alert.message, preferredStyle: .alert)
        ac.addTextField { $0.text = alert.text.wrappedValue }

        ac.addAction(UIAlertAction(title: "Cancel", style: .cancel) { _ in
            self.alert = nil
        })
        ac.addAction(UIAlertAction(title: "Save", style: .default) { _ in
            if let t = ac.textFields?.first?.text { alert.text.wrappedValue = t }
            alert.onSave()
            self.alert = nil
        })

        uiViewController.present(ac, animated: true)
    }
}

extension View {
    func textFieldAlert(_ alert: Binding<TextFieldAlert?>) -> some View {
        background(TextFieldAlertPresenter(alert: alert))
    }
}
