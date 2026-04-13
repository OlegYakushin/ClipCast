//
//  FaceCamController.swift
//  ScreenRecorder
//
//  Created by Oleg Yakushin on 27/8/25.
//

import Foundation
import AVFoundation
import AVFoundation
import SwiftUI

final class FaceCamController: NSObject, ObservableObject {

    enum State { case idle, preview, recording }
    @Published private(set) var state: State = .idle

    let session = AVCaptureSession()
    private let queue = DispatchQueue(label: "facecam.controller")
    private let movieOutput = AVCaptureMovieFileOutput()

    private var finishHandler: ((Result<URL,Error>) -> Void)?
    private(set) var currentFileURL: URL?

    override init() {
        super.init()
        configureSession()
    }

    private func log(_ items: Any...) {
        print("[FaceCam]", items.map { "\($0)" }.joined(separator: " "))
    }

    // MARK: - Permissions

    private func checkPermissions(completion: @escaping (Error?) -> Void) {
        func err(_ msg: String) -> NSError {
            NSError(domain: "FaceCamController", code: -400, userInfo: [NSLocalizedDescriptionKey: msg])
        }
        let camStatus = AVCaptureDevice.authorizationStatus(for: .video)
        let micStatus = AVCaptureDevice.authorizationStatus(for: .audio)

        func proceed() {
            if AVCaptureDevice.authorizationStatus(for: .video) != .authorized {
                completion(err("Camera permission not granted"))
            } else if AVCaptureDevice.authorizationStatus(for: .audio) != .authorized {
                completion(err("Microphone permission not granted"))
            } else {
                completion(nil)
            }
        }

        switch camStatus {
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) { _ in
                if micStatus == .notDetermined {
                    AVCaptureDevice.requestAccess(for: .audio) { _ in proceed() }
                } else { proceed() }
            }
        default:
            if micStatus == .notDetermined {
                AVCaptureDevice.requestAccess(for: .audio) { _ in proceed() }
            } else { proceed() }
        }
    }

    // MARK: - Session

    private func configureSession() {
        session.beginConfiguration()
        session.sessionPreset = .high

        // видео (front)
        if let cam = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .front),
           let vin = try? AVCaptureDeviceInput(device: cam),
           session.canAddInput(vin) {
            session.addInput(vin)
        } else {
            log("❌ cannot add front camera input")
        }

        // аудио (mic)
        if let mic = AVCaptureDevice.default(for: .audio),
           let ain = try? AVCaptureDeviceInput(device: mic),
           session.canAddInput(ain) {
            session.addInput(ain)
        } else {
            log("⚠️ no microphone input (audio track may be missing)")
        }

        guard session.canAddOutput(movieOutput) else {
            log("❌ cannot add movie output")
            session.commitConfiguration()
            return
        }
        session.addOutput(movieOutput)
        if let conn = movieOutput.connection(with: .video) {
            conn.videoOrientation = .portrait
            if conn.isVideoMirroringSupported { conn.isVideoMirrored = true }
            conn.preferredVideoStabilizationMode = .auto
        }
        session.commitConfiguration()
    }

    // MARK: - Preview

    func startPreview() {
        queue.async {
            guard !self.session.isRunning else { return }
            self.session.startRunning()
            DispatchQueue.main.async {
                self.state = .preview
                self.log("▶️ preview started (session running:", self.session.isRunning, ")")
            }
        }
    }

    func stopPreview() {
        queue.async {
            guard self.session.isRunning, self.state != .recording else { return }
            self.session.stopRunning()
            DispatchQueue.main.async {
                self.state = .idle
                self.log("⏹️ preview stopped")
            }
        }
    }

    // MARK: - Recording

    func startRecording(completion: @escaping (Error?) -> Void) {
        checkPermissions { [weak self] permErr in
            guard let self else { return }
            if let permErr { self.log("❌ permissions:", permErr.localizedDescription); completion(permErr); return }

            self.startPreview()

            self.queue.async {
                // Ждём до 2 сек появления video-connection и реального запуска сессии
                let start = Date()
                while (!self.session.isRunning || self.movieOutput.connection(with: .video) == nil) &&
                        Date().timeIntervalSince(start) < 2.0 {
                    usleep(20_000)
                }

                guard let conn = self.movieOutput.connection(with: .video) else {
                    DispatchQueue.main.async {
                        let e = NSError(domain: "FaceCamController", code: -100,
                                        userInfo: [NSLocalizedDescriptionKey:"No video connection"])
                        self.log("❌", e.localizedDescription)
                        completion(e)
                    }
                    return
                }
                conn.videoOrientation = .portrait
                if conn.isVideoMirroringSupported { conn.isVideoMirrored = true }
                conn.preferredVideoStabilizationMode = .auto

                if self.movieOutput.isRecording {
                    DispatchQueue.main.async {
                        self.log("ℹ️ already recording; ignoring start")
                        completion(nil)
                    }
                    return
                }

                let url = FileManager.default.temporaryDirectory
                    .appendingPathComponent("face_\(UUID().uuidString).mov")
                self.currentFileURL = url

                DispatchQueue.main.async {
                    self.log("⏺️ startRecording →", url.lastPathComponent)
                    self.finishHandler = nil
                    self.movieOutput.startRecording(to: url, recordingDelegate: self)
                    // ВАЖНО: реальный старт подтвердится делегатом didStartRecording
                    // но чтобы не блокировать UI — отдаём completion сразу.
                    completion(nil)
                }
            }
        }
    }

    func stopRecording(completion: @escaping (Result<URL,Error>) -> Void) {
        guard state == .recording || movieOutput.isRecording else {
            completion(.failure(NSError(domain: "FaceCamController", code: -1,
                                        userInfo: [NSLocalizedDescriptionKey:"Not recording"])))
            return
        }
        finishHandler = { [weak self] res in
            self?.state = .preview
            completion(res)
        }
        log("⏹️ stopRecording requested")
        movieOutput.stopRecording()
    }
}

// MARK: - Delegate

extension FaceCamController: AVCaptureFileOutputRecordingDelegate {

    func fileOutput(_ output: AVCaptureFileOutput,
                    didStartRecordingTo fileURL: URL,
                    from connections: [AVCaptureConnection]) {
        state = .recording
        let hasVideoConn = (output.connection(with: .video) != nil)
        print("[FaceCam] ✅ didStartRecording:", fileURL.lastPathComponent,
              "| videoConn:", hasVideoConn,
              "| isRecording:", movieOutput.isRecording)
    }

    func fileOutput(_ output: AVCaptureFileOutput,
                    didFinishRecordingTo outputFileURL: URL,
                    from connections: [AVCaptureConnection],
                    error: Error?) {
        if let error {
            print("[FaceCam] ❌ didFinishRecording error:", error.localizedDescription)
            finishHandler?(.failure(error))
        } else {
            print("[FaceCam] ✅ didFinishRecording:", outputFileURL.lastPathComponent)
            // быстрый осмотр файла
            probeFaceFile(outputFileURL)
            let a = AVAsset(url: outputFileURL)
            print("[FaceCam] tracks → video:",
                  a.tracks(withMediaType: .video).count,
                  "audio:", a.tracks(withMediaType: .audio).count,
                  "dur:", String(format: "%.2f", CMTimeGetSeconds(a.duration)))
            finishHandler?(.success(outputFileURL))
        }
        finishHandler = nil
    }
}
import SwiftUI
import AVFoundation

struct FaceCamPreviewView: UIViewRepresentable {
    let session: AVCaptureSession

    func makeUIView(context: Context) -> PreviewView {
        let v = PreviewView()
        v.videoPreviewLayer.videoGravity = .resizeAspectFill
        v.layer.cornerRadius = 12
        v.clipsToBounds = true
        v.videoPreviewLayer.session = session
        v.videoPreviewLayer.connection?.videoOrientation = .portrait
        v.videoPreviewLayer.connection?.automaticallyAdjustsVideoMirroring = false
        v.videoPreviewLayer.connection?.isVideoMirrored = true
        return v
    }

    func updateUIView(_ uiView: PreviewView, context: Context) {
        if uiView.videoPreviewLayer.session !== session {
            uiView.videoPreviewLayer.session = session
        }
    }

    final class PreviewView: UIView {
        override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }
        var videoPreviewLayer: AVCaptureVideoPreviewLayer { layer as! AVCaptureVideoPreviewLayer }
    }
}
 func normalizeUpright(url: URL, completion: @escaping (Result<URL,Error>) -> Void) {
    let asset = AVAsset(url: url)
    guard let tr = asset.tracks(withMediaType: .video).first else {
        completion(.failure(NSError(domain: "Normalize", code: -1, userInfo: [NSLocalizedDescriptionKey:"No video track"])))
        return
    }

    let renderSize: CGSize = {
        let rect = CGRect(origin: .zero, size: tr.naturalSize).applying(tr.preferredTransform)
        return CGSize(width: abs(rect.width), height: abs(rect.height))
    }()

    // Upright transform (обнулим сдвиг в (0,0))
    var up = tr.preferredTransform
    let rect = CGRect(origin: .zero, size: tr.naturalSize).applying(up)
    up.tx -= rect.minX; up.ty -= rect.minY

    // Слои
    let comp = AVMutableComposition()
    let v = comp.addMutableTrack(withMediaType: .video, preferredTrackID: kCMPersistentTrackID_Invalid)!
    try? v.insertTimeRange(.init(start: .zero, duration: asset.duration), of: tr, at: .zero)

    let instr = AVMutableVideoCompositionInstruction()
    instr.timeRange = .init(start: .zero, duration: asset.duration)
    let layer = AVMutableVideoCompositionLayerInstruction(assetTrack: v)
    layer.setTransform(up, at: .zero)
    instr.layerInstructions = [layer]

    let vc = AVMutableVideoComposition()
    vc.instructions = [instr]
    vc.renderSize = renderSize
    vc.frameDuration = CMTime(value: 1, timescale: 30)

    let out = FileManager.default.temporaryDirectory.appendingPathComponent("upright_\(UUID().uuidString).mp4")
    try? FileManager.default.removeItem(at: out)
    guard let exp = AVAssetExportSession(asset: comp, presetName: AVAssetExportPresetHighestQuality) else {
        completion(.failure(NSError(domain: "Normalize", code: -2, userInfo: [NSLocalizedDescriptionKey:"No exporter"])))
        return
    }
    exp.videoComposition = vc
    exp.outputFileType = .mp4
    exp.outputURL = out
    exp.exportAsynchronously {
        DispatchQueue.main.async {
            if exp.status == .completed { completion(.success(out)) }
            else { completion(.failure(exp.error ?? NSError(domain: "Normalize", code: -3))) }
        }
    }
}
