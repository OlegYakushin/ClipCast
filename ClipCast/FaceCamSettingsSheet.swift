//
//  FaceCamSettingsSheet.swift
//  ScreenRecorder
//
//  Created by Oleg Yakushin on 27/8/25.
//

import SwiftUI

struct FaceCamSettingsSheet: View {
    @Binding var selectedCorner: FaceCorner
    @Binding var zoomIndex: Int
    let onClose: () -> Void

    var body: some View {
        VStack {
            Spacer()
            VStack(spacing: 16) {
                RoundedRectangle(cornerRadius: 2).frame(width: 40, height: 4).opacity(0.3).padding(.top, 8)

                HStack {
                    Text("Face Cam").font(.headline)
                    Spacer()
                    Button(action: onClose) { Image(systemName: "xmark") }
                }

                // grid corners
                VStack(spacing: 10) {
                    HStack(spacing: 10) {
                        cornerButton(.topLeft)
                        cornerButton(.topRight)
                    }
                    HStack(spacing: 10) {
                        cornerButton(.bottomLeft)
                        cornerButton(.bottomRight)
                    }
                }

                // zoom selector (3 шага)
                HStack(spacing: 10) {
                    zoomPill(0, title: "1×")
                    zoomPill(1, title: "1.2×")
                    zoomPill(2, title: "1.4×")
                }
                .padding(.top, 6)

                Button(action: onClose) {
                    Text("Apply").fontWeight(.semibold)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(Capsule().fill(Color.blue))
                        .foregroundStyle(.white)
                }
            }
            .padding(16)
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
            .padding(.horizontal, 12)
            .padding(.bottom, 12)
        }
        .ignoresSafeArea(edges: .bottom)
    }

    private func cornerButton(_ c: FaceCorner) -> some View {
        Button {
            selectedCorner = c
        } label: {
            RoundedRectangle(cornerRadius: 12)
                .fill(c == selectedCorner ? Color.blue.opacity(0.25) : Color.white.opacity(0.06))
                .frame(width: 120, height: 60)
                .overlay(
                    RoundedRectangle(cornerRadius: 12).stroke(
                        c == selectedCorner ? Color.blue : .white.opacity(0.1), lineWidth: 1
                    )
                )
                .overlay(Text(label(for: c)).font(.subheadline))
        }
        .buttonStyle(.plain)
    }

    private func label(for c: FaceCorner) -> String {
        switch c {
        case .topLeft: "Top Left"; case .topRight: "Top Right"
        case .bottomLeft: "Bottom Left"; case .bottomRight: "Bottom Right"
        }
    }

    private func zoomPill(_ idx: Int, title: String) -> some View {
        Button { zoomIndex = idx } label: {
            Text(title).fontWeight(.semibold)
                .padding(.vertical, 10).padding(.horizontal, 16)
                .background(Capsule().fill(idx == zoomIndex ? Color.blue.opacity(0.25) : Color.white.opacity(0.06)))
                .overlay(Capsule().stroke(idx == zoomIndex ? Color.blue : .white.opacity(0.1)))
        }
        .buttonStyle(.plain)
    }
}
import AVFoundation

final class FaceCamRecorder: NSObject {
    enum State { case idle, starting, recording, stopping }
    private(set) var state: State = .idle

    private let session = AVCaptureSession()
    private let queue = DispatchQueue(label: "facecam.session")
    private let movieOutput = AVCaptureMovieFileOutput()

    private var outputURL: URL?

    override init() {
        super.init()
        configureSession()
    }

    private func configureSession() {
        session.beginConfiguration()
        session.sessionPreset = .high

        // Видеовход (front)
        guard let cam = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .front),
              let vIn = try? AVCaptureDeviceInput(device: cam),
              session.canAddInput(vIn) else { return }
        session.addInput(vIn)

        // Аудиовход (mic)
        if let mic = AVCaptureDevice.default(for: .audio),
           let aIn = try? AVCaptureDeviceInput(device: mic),
           session.canAddInput(aIn) {
            session.addInput(aIn)
        }

        // Выход в файл
        guard session.canAddOutput(movieOutput) else { return }
        session.addOutput(movieOutput)

        if let conn = movieOutput.connection(with: .video) {
            conn.videoOrientation = .portrait
            if conn.isVideoMirroringSupported { conn.isVideoMirrored = true } // зеркало
            conn.preferredVideoStabilizationMode = .auto
        }

        session.commitConfiguration()
    }

    func start(completion: @escaping (Error?) -> Void) {
        guard state == .idle else { completion(nil); return }
        state = .starting

        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("face_\(UUID().uuidString).mov")
        outputURL = url

        queue.async {
            if !self.session.isRunning { self.session.startRunning() }
            DispatchQueue.main.async {
                self.movieOutput.startRecording(to: url, recordingDelegate: self)
                self.state = .recording
                completion(nil)
            }
        }
    }

    func stop(completion: @escaping (Result<URL,Error>) -> Void) {
        guard state == .recording else {
            completion(.failure(NSError(domain: "FaceCamRecorder", code: -1,
                userInfo: [NSLocalizedDescriptionKey:"Not recording"])))
            return
        }
        state = .stopping
        movieOutput.stopRecording()

        // делегат отдаст файл
        self.onFinish = { [weak self] result in
            self?.state = .idle
            completion(result)
        }
    }

    // MARK: delegate plumbing
    private var onFinish: ((Result<URL,Error>) -> Void)?
}

extension FaceCamRecorder: AVCaptureFileOutputRecordingDelegate {
    func fileOutput(_ output: AVCaptureFileOutput,
                    didFinishRecordingTo outputFileURL: URL,
                    from connections: [AVCaptureConnection],
                    error: Error?) {
        if let error { onFinish?(.failure(error)) }
        else { onFinish?(.success(outputFileURL)) }
        onFinish = nil
        queue.async { if self.session.isRunning { self.session.stopRunning() } }
    }
}

import AVFoundation
import CoreMedia
import CoreGraphics

enum VideoPipComposer {
    
    static func compose(
        backgroundURL: URL,
        faceURL: URL,
        corner: FaceCorner,
        zoomIndex: Int,            // 0,1,2
        bgVolume: Float = 0.35,
        voiceVolume: Float = 1.0,
        debug: Bool = true,
        
        // 🔎 отладочные флаги
        faceOnTop: Bool = true,                // true → лицо поверх фона
        dimBackgroundForDebug: Bool = false,   // true → фон делаем полупрозрачным
        
        completion: @escaping (Result<URL,Error>) -> Void
    ) {
        func log(_ items: Any...) { if debug { print("[PIP]", items.map { "\($0)" }.joined(separator: " ")) } }
        func fmt(_ t: CGAffineTransform) -> String { String(format: "a:%.3f b:%.3f c:%.3f d:%.3f tx:%.2f ty:%.2f", t.a,t.b,t.c,t.d,t.tx,t.ty) }
        
        let bgAsset = AVAsset(url: backgroundURL)
        let faceAsset = AVAsset(url: faceURL)
        
        let keys = ["tracks","duration","preferredTransform"]
        bgAsset.loadValuesAsynchronously(forKeys: keys)
        faceAsset.loadValuesAsynchronously(forKeys: keys) {
            do {
                _ = try bgAsset.statusOfValue(forKey: "tracks", error: nil)
                _ = try faceAsset.statusOfValue(forKey: "tracks", error: nil)
                
                guard let bgV = bgAsset.tracks(withMediaType: .video).first else { throw err("No bg video track") }
                guard let faceV = faceAsset.tracks(withMediaType: .video).first else { throw err("No face video track") }
                
                let bgA = bgAsset.tracks(withMediaType: .audio).first
                let faceA = faceAsset.tracks(withMediaType: .audio).first
                
                let bgSize = transformedSize(of: bgV)
                let faceSizeUpr = transformedSize(of: faceV)
                
                log("BG video:", bgAsset.tracks(withMediaType: .video).count,
                    "audio:", bgAsset.tracks(withMediaType: .audio).count,
                    "natural:", bgV.naturalSize, "pref:", fmt(bgV.preferredTransform))
                log("FACE video:", faceAsset.tracks(withMediaType: .video).count,
                    "audio:", faceAsset.tracks(withMediaType: .audio).count,
                    "natural:", faceV.naturalSize, "pref:", fmt(faceV.preferredTransform))
                log("Render bgSize:", bgSize, "faceUprightSize:", faceSizeUpr)
                
                let duration = CMTimeMinimum(bgAsset.duration, faceAsset.duration)
                
                // ---- COMPOSITION ----
                let comp = AVMutableComposition()
                let compBgV = comp.addMutableTrack(withMediaType: .video, preferredTrackID: kCMPersistentTrackID_Invalid)!
                try compBgV.insertTimeRange(.init(start: .zero, duration: duration), of: bgV, at: .zero)
                
                let compFaceV = comp.addMutableTrack(withMediaType: .video, preferredTrackID: kCMPersistentTrackID_Invalid)!
                try compFaceV.insertTimeRange(.init(start: .zero, duration: duration), of: faceV, at: .zero)
                
                // audio
                var mixParams: [AVAudioMixInputParameters] = []
                if let bgA, let compBgA = comp.addMutableTrack(withMediaType: .audio, preferredTrackID: kCMPersistentTrackID_Invalid) {
                    try? compBgA.insertTimeRange(.init(start: .zero, duration: duration), of: bgA, at: .zero)
                    let p = AVMutableAudioMixInputParameters(track: compBgA); p.setVolume(bgVolume, at: .zero); mixParams.append(p)
                }
                if let faceA, let compFaceA = comp.addMutableTrack(withMediaType: .audio, preferredTrackID: kCMPersistentTrackID_Invalid) {
                    try? compFaceA.insertTimeRange(.init(start: .zero, duration: duration), of: faceA, at: .zero)
                    let p = AVMutableAudioMixInputParameters(track: compFaceA); p.setVolume(voiceVolume, at: .zero); mixParams.append(p)
                }
                let audioMix = AVMutableAudioMix(); audioMix.inputParameters = mixParams
                let vc = AVMutableVideoComposition()
                vc.renderSize = bgSize
                vc.frameDuration = CMTime(value: 1, timescale: 30)
                vc.sourceTrackIDForFrameTiming = compBgV.trackID
                
                // фон
                let bgLayer = AVMutableVideoCompositionLayerInstruction(assetTrack: compBgV)
                let bgUp = uprightTransform(preferred: bgV.preferredTransform, naturalSize: bgV.naturalSize)
                bgLayer.setTransform(bgUp, at: .zero)
                if dimBackgroundForDebug {
                    bgLayer.setOpacityRamp(fromStartOpacity: 0.4, toEndOpacity: 0.4, timeRange: .init(start: .zero, duration: duration))
                } else {
                    bgLayer.setOpacity(1.0, at: .zero)
                }
                let faceLayer = AVMutableVideoCompositionLayerInstruction(assetTrack: compFaceV)
                
                let sideFrac: CGFloat = [0.24, 0.30, 0.36][max(0, min(2, zoomIndex))]
                let targetW = bgSize.width * sideFrac
                let scale = targetW / faceSizeUpr.width
                let scaled = CGSize(width: faceSizeUpr.width * scale, height: faceSizeUpr.height * scale)
                
                let margin: CGFloat = 20
              
                var tx = margin, ty = margin
                switch corner {
                case .topLeft:
                    (tx, ty) = (margin, margin)
                case .topRight:
                    (tx, ty) = (bgSize.width - scaled.width - margin, margin)
                case .bottomLeft:
                    (tx, ty) = (margin, bgSize.height - scaled.height - margin)
                case .bottomRight:
                    (tx, ty) = (bgSize.width - scaled.width - margin,
                                bgSize.height - scaled.height - margin)
                }
                let faceUp = uprightTransform(preferred: faceV.preferredTransform, naturalSize: faceV.naturalSize)
                var t = faceUp
                t = t.concatenating(CGAffineTransform(scaleX: scale, y: scale))
                t = t.concatenating(CGAffineTransform(translationX: tx, y: ty))
                faceLayer.setTransform(t, at: .zero)
                faceLayer.setOpacity(1.0, at: .zero)
                
                // Порядок слоёв
                let order = faceOnTop ? [bgLayer, faceLayer] : [faceLayer, bgLayer]
                let instr = AVMutableVideoCompositionInstruction()
                instr.timeRange = .init(start: .zero, duration: duration)
                instr.layerInstructions = [faceLayer, bgLayer]
                vc.instructions = [instr]
                
                log("order:", faceOnTop ? "bg -> FACE (лицо сверху)" : "FACE -> bg (фон сверху)")
                log("bgTrackID:", compBgV.trackID, "faceTrackID:", compFaceV.trackID)
                log("FACE scaled:", scaled, "at tx:", tx, "ty:", ty)
                log("FACE transform:", fmt(t))
                if dimBackgroundForDebug { log("⚠️ dimBackgroundForDebug = ON (фон 40%)") }
                
                // export
                let outURL = FileManager.default.temporaryDirectory.appendingPathComponent("pip_\(UUID().uuidString).mp4")
                try? FileManager.default.removeItem(at: outURL)
                
                guard let exporter = AVAssetExportSession(asset: comp, presetName: AVAssetExportPresetHighestQuality) else {
                    throw err("No exporter")
                }
                exporter.outputURL = outURL
                exporter.outputFileType = .mp4
                exporter.videoComposition = vc
                exporter.audioMix = audioMix
                
                if debug {
                    let timer = DispatchSource.makeTimerSource()
                    timer.schedule(deadline: .now(), repeating: 0.2)
                    timer.setEventHandler { [weak exporter] in
                        guard let ex = exporter else { return }
                        print(String(format: "[PIP] progress: %.0f%%", ex.progress * 100))
                    }
                    timer.resume()
                    exporter.exportAsynchronously { timer.cancel(); finish() }
                } else {
                    exporter.exportAsynchronously { finish() }
                }
                
                func finish() {
                    DispatchQueue.main.async {
                        switch exporter.status {
                        case .completed:
                            log("Export OK →", outURL.lastPathComponent)
                            completion(.success(outURL))
                        case .failed:
                            log("Export failed:", exporter.error?.localizedDescription ?? "unknown")
                            completion(.failure(exporter.error ?? err("Export failed")))
                        default:
                            log("Export status:", exporter.status.rawValue)
                            completion(.failure(err("Export status \(exporter.status.rawValue)")))
                        }
                    }
                }
                
            } catch {
                DispatchQueue.main.async { completion(.failure(error)) }
            }
        }
    }
}

    // MARK: helpers

    private func err(_ msg: String) -> NSError {
        NSError(domain: "VideoPipComposer", code: -1, userInfo: [NSLocalizedDescriptionKey: msg])
    }

    private func transformedSize(of track: AVAssetTrack) -> CGSize {
        let rect = CGRect(origin: .zero, size: track.naturalSize).applying(track.preferredTransform)
        return CGSize(width: abs(rect.width), height: abs(rect.height))
    }

    /// Делает transform «вверх» и сдвигает так, чтобы top-left = (0,0)
    private func uprightTransform(preferred: CGAffineTransform, naturalSize: CGSize) -> CGAffineTransform {
        var t = preferred
        // после применения preferredTransform прямоугольник может быть не в (0,0)
        let rect = CGRect(origin: .zero, size: naturalSize).applying(t)
        t.tx -= rect.minX
        t.ty -= rect.minY
        return t
    }

func probeFaceFile(_ url: URL) {
    let a = AVAsset(url: url)
    let v = a.tracks(withMediaType: .video).first
    let fps = v?.nominalFrameRate ?? 0
    let t  = v?.preferredTransform ?? .identity
    let ns = v?.naturalSize ?? .zero
    let rect = CGRect(origin: .zero, size: ns).applying(t)
    let upr = CGSize(width: abs(rect.width), height: abs(rect.height))
    print("[FACE] dur:", String(format: "%.2f", CMTimeGetSeconds(a.duration)),
          "fps:", fps, "natural:", ns, "upr:", upr, "transform:", t)

    // Пробуем вытащить один кадр (0.2s) в JPEG — если кадра нет, будет ошибка
    let gen = AVAssetImageGenerator(asset: a)
    gen.appliesPreferredTrackTransform = true
    do {
        let cg = try gen.copyCGImage(at: CMTime(seconds: 0.2, preferredTimescale: 600), actualTime: nil)
        let data = UIImage(cgImage: cg).jpegData(compressionQuality: 0.8)!
        let tmp = FileManager.default.temporaryDirectory.appendingPathComponent("face_probe_\(UUID().uuidString).jpg")
        try data.write(to: tmp)
        print("[FACE] wrote thumb →", tmp.path)
    } catch {
        print("[FACE] thumb fail:", error.localizedDescription)
    }
}
