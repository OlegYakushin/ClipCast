//
//  SampleHandler.swift
//  ScreenRecoerderBroadcast
//
//  Created by Oleg Yakushin on 25/8/25.
//

import ReplayKit
import AVFoundation
import UniformTypeIdentifiers

final class SampleHandler: RPBroadcastSampleHandler {

    private var writer: AVAssetWriter?
    private var vIn: AVAssetWriterInput?
    private var aIn: AVAssetWriterInput?
    private var started = false


    private var outputURL: URL {
        let dir = FileManager.default
            .containerURL(forSecurityApplicationGroupIdentifier: "group.screenrecorder.stephen")!
            .appendingPathComponent("Recordings", isDirectory: true)
        if !FileManager.default.fileExists(atPath: dir.path) {
            try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        }
        return dir.appendingPathComponent("broadcast_\(UUID().uuidString).mp4")
    }

    // MARK: - Lifecycle

    override func broadcastStarted(withSetupInfo setupInfo: [String : NSObject]?) {
        // Ничего не инициализируем здесь — ждём первый видео-семпл,
        // чтобы взять реальные размеры кадра.
        writer = nil; vIn = nil; aIn = nil; started = false
    }

    override func broadcastFinished() {
        vIn?.markAsFinished()
        aIn?.markAsFinished()
        writer?.finishWriting { }
        writer = nil; vIn = nil; aIn = nil; started = false
    }

    // MARK: - Samples

    override func processSampleBuffer(_ sb: CMSampleBuffer, with sampleBufferType: RPSampleBufferType) {
        switch sampleBufferType {
        case .video:
            // Лениво создаём writer на первом видео семпле
            if writer == nil {
                do { try setupWriter(using: sb) }
                catch { finishBroadcastWithError(error); return }
            }
            appendVideo(sb)

        case .audioApp, .audioMic:
            // Если аудио пришло раньше видео — игнорируем, пока не инициализировались
            guard writer != nil else { return }
            appendAudio(sb)

        @unknown default:
            break
        }
    }

    // MARK: - Private

    private func setupWriter(using firstVideoSample: CMSampleBuffer) throws {
        guard let desc = CMSampleBufferGetFormatDescription(firstVideoSample) else {
            throw NSError(domain: "SampleHandler", code: -1, userInfo: [NSLocalizedDescriptionKey: "No format description"])
        }

        // Реальные размеры кадра из семпла
        let dims = CMVideoFormatDescriptionGetDimensions(desc)
        let width  = makeEven(Int(dims.width))
        let height = makeEven(Int(dims.height))

        // Масштабируем битрейт от базы под площадь кадра (1080x1920 → 6 Мбит/с)
        let targetBitrate = scaledBitrate(width: width, height: height)

        let w = try AVAssetWriter(outputURL: outputURL, fileType: .mp4)

        let vSettings: [String: Any] = [
            AVVideoCodecKey: AVVideoCodecType.h264,
            AVVideoWidthKey: width,
            AVVideoHeightKey: height,
            AVVideoCompressionPropertiesKey: [
                AVVideoAverageBitRateKey: targetBitrate,
                AVVideoProfileLevelKey: AVVideoProfileLevelH264HighAutoLevel
            ]
        ]
        let v = AVAssetWriterInput(mediaType: .video, outputSettings: vSettings)
        v.expectsMediaDataInRealTime = true

        // Аудио (AAC 128k, 44.1kHz, стерео)
        let aSettings: [String: Any] = [
            AVFormatIDKey: kAudioFormatMPEG4AAC,
            AVNumberOfChannelsKey: 2,
            AVSampleRateKey: 44_100,
            AVEncoderBitRateKey: 128_000
        ]
        let a = AVAssetWriterInput(mediaType: .audio, outputSettings: aSettings)
        a.expectsMediaDataInRealTime = true

        guard w.canAdd(v), w.canAdd(a) else {
            throw NSError(domain: "SampleHandler", code: -2, userInfo: [NSLocalizedDescriptionKey: "Cannot add inputs"])
        }
        w.add(v); w.add(a)

        writer = w; vIn = v; aIn = a; started = false
    }

    private func appendVideo(_ sb: CMSampleBuffer) {
        guard let w = writer, let vIn = vIn else { return }

        if !started {
            let pts = CMSampleBufferGetPresentationTimeStamp(sb)
            w.startWriting()
            w.startSession(atSourceTime: pts)
            started = true
        }
        if vIn.isReadyForMoreMediaData {
            _ = vIn.append(sb)
        }
    }

    private func appendAudio(_ sb: CMSampleBuffer) {
        guard let aIn = aIn, let _ = writer else { return }
        if aIn.isReadyForMoreMediaData {
            _ = aIn.append(sb)
        }
    }

    // Чётные размеры для H.264
    @inline(__always) private func makeEven(_ x: Int) -> Int { x & ~1 }

    // Простой скейл битрейта по площади кадра
    private func scaledBitrate(width: Int, height: Int) -> Int {
        let baseWH = 1080 * 1920
        let base: Double = 6_000_000 // 6 Мбит/с для 1080p
        let factor = Double(width * height) / Double(baseWH)
        let scaled = base * factor
        // ограничим разумными рамками
        return Int(min(max(scaled, 2_000_000), 20_000_000))
    }
}
