//
//  ScreenCaptureWriter.swift
//  ScreenRecorder
//
//  Created by Oleg Yakushin on 27/8/25.
//

import SwiftUI
import AVFoundation
import ReplayKit

final class ScreenCaptureWriter {
    enum State { case idle, starting, running, stopping }
    private(set) var state: State = .idle

    private var writer: AVAssetWriter?
    private var vIn: AVAssetWriterInput?
    private var aIn: AVAssetWriterInput?
    private var started = false
    private var firstPTS: CMTime?

    private lazy var outURL: URL = {
        let dir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        return dir.appendingPathComponent("reaction_\(UUID().uuidString).mp4")
    }()

    /// Старт захвата. Completion вызывается на main.
    func start(microphone: Bool = true, completion: @escaping (Error?) -> Void) {
        guard state == .idle else { completion(NSError(domain: "SCW", code: -10, userInfo: [NSLocalizedDescriptionKey:"Not idle"])); return }
        state = .starting

        let rec = RPScreenRecorder.shared()
        rec.isMicrophoneEnabled = microphone
        rec.isCameraEnabled = false // камеру мы выводим сами через AVCapture

        rec.startCapture(
            handler: { [weak self] sb, type, err in
                if let err { print("capture handler error:", err); return }
                self?.process(sb, type: type)
            },
            completionHandler: { [weak self] err in
                DispatchQueue.main.async {
                    if let err {
                        self?.state = .idle
                        completion(err)
                    } else {
                        self?.state = .running
                        completion(nil)
                    }
                }
            }
        )
    }

    func stop(completion: @escaping (Result<URL,Error>) -> Void) {
        guard state == .running else {
            completion(.failure(NSError(domain: "SCW", code: -11, userInfo: [NSLocalizedDescriptionKey:"Not running"])))
            return
        }
        state = .stopping

        RPScreenRecorder.shared().stopCapture { [weak self] err in
            guard let self else { return }
            if let err {
                DispatchQueue.main.async {
                    self.state = .idle
                    completion(.failure(err))
                }
                return
            }
            self.vIn?.markAsFinished()
            self.aIn?.markAsFinished()
            self.writer?.finishWriting {
                let url = self.writer?.outputURL
                self.reset()
                DispatchQueue.main.async {
                    if let url { completion(.success(url)) }
                    else { completion(.failure(NSError(domain: "SCW", code: -12, userInfo: [NSLocalizedDescriptionKey:"No output URL"])) ) }
                }
            }
        }
    }

    private func reset() {
        writer = nil; vIn = nil; aIn = nil; started = false; firstPTS = nil
        state = .idle
        outURL = {
            let dir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            return dir.appendingPathComponent("reaction_\(UUID().uuidString).mp4")
        }()
    }

    // MARK: writer

    private func ensureWriter(for sb: CMSampleBuffer) throws {
        guard writer == nil else { return }
        guard let fd = CMSampleBufferGetFormatDescription(sb) else { throw NSError(domain: "SCW", code: -1) }
        let dims = CMVideoFormatDescriptionGetDimensions(fd)
        let w = makeEven(Int(dims.width)), h = makeEven(Int(dims.height))

        let aw = try AVAssetWriter(outputURL: outURL, fileType: .mp4)
        let v = AVAssetWriterInput(mediaType: .video, outputSettings: [
            AVVideoCodecKey: AVVideoCodecType.h264,
            AVVideoWidthKey: w, AVVideoHeightKey: h,
            AVVideoCompressionPropertiesKey: [
                AVVideoAverageBitRateKey: scaledBitrate(width: w, height: h),
                AVVideoProfileLevelKey: AVVideoProfileLevelH264HighAutoLevel
            ]
        ])
        v.expectsMediaDataInRealTime = true

        let a = AVAssetWriterInput(mediaType: .audio, outputSettings: [
            AVFormatIDKey: kAudioFormatMPEG4AAC,
            AVNumberOfChannelsKey: 2,
            AVSampleRateKey: 44_100,
            AVEncoderBitRateKey: 128_000
        ])
        a.expectsMediaDataInRealTime = true

        aw.add(v); aw.add(a)
        writer = aw; vIn = v; aIn = a; started = false
    }

    private func process(_ sb: CMSampleBuffer, type: RPSampleBufferType) {
        switch type {
        case .video:
            if writer == nil { try? ensureWriter(for: sb) }
            guard let writer, let vIn else { return }
            if !started {
                firstPTS = CMSampleBufferGetPresentationTimeStamp(sb)
                writer.startWriting()
                writer.startSession(atSourceTime: firstPTS ?? .zero)
                started = true
            }
            if vIn.isReadyForMoreMediaData { _ = vIn.append(sb) }

        case .audioMic, .audioApp:
            guard let aIn, started else { return }
            if aIn.isReadyForMoreMediaData { _ = aIn.append(sb) }

        @unknown default: break
        }
    }

    @inline(__always) private func makeEven(_ x: Int) -> Int { x & ~1 }
    private func scaledBitrate(width: Int, height: Int) -> Int {
        let baseWH = 1080 * 1920
        let base: Double = 6_000_000
        let factor = Double(width * height) / Double(baseWH)
        return Int(min(max(base * factor, 2_000_000), 20_000_000))
    }
}
