//
//  InAppScreenRecorder.swift
//  ScreenRecorder
//
//  Created by Oleg Yakushin on 25/8/25.
//

import Foundation
import ReplayKit
import AVFoundation

final class InAppScreenRecorder: NSObject {
    static let shared = InAppScreenRecorder()
    private let recorder = RPScreenRecorder.shared()

    private var writer: AVAssetWriter?
    private var vInput: AVAssetWriterInput?
    private var aInput: AVAssetWriterInput?
    private var didStartSession = false
    private let writerQueue = DispatchQueue(label: "screen.writer.queue")

    private(set) var outputURL: URL?

    func startRecording(enableMicrophone: Bool = true,
                        completion: @escaping (Result<URL, Error>) -> Void) {
        guard recorder.isAvailable else {
            completion(.failure(NSError(domain: "Screen", code: -1,
                userInfo: [NSLocalizedDescriptionKey: "ReplayKit недоступен"])))
            return
        }

        recorder.isMicrophoneEnabled = enableMicrophone
        let url = RecordingFileManager.shared.newTempURL(name: "screen")

        do {
            let w = try AVAssetWriter(outputURL: url, fileType: .mp4)

            let v = AVAssetWriterInput(mediaType: .video, outputSettings: [
                AVVideoCodecKey: AVVideoCodecType.h264,
                AVVideoWidthKey: 1080,
                AVVideoHeightKey: 1920,
                AVVideoCompressionPropertiesKey: [AVVideoAverageBitRateKey: 6_000_000]
            ])
            v.expectsMediaDataInRealTime = true

            let a = AVAssetWriterInput(mediaType: .audio, outputSettings: [
                AVFormatIDKey: kAudioFormatMPEG4AAC,
                AVNumberOfChannelsKey: 2,
                AVSampleRateKey: 44_100,
                AVEncoderBitRateKey: 128_000
            ])
            a.expectsMediaDataInRealTime = true

            guard w.canAdd(v) && w.canAdd(a) else {
                throw NSError(domain: "Screen", code: -2)
            }
            w.add(v); w.add(a)

            writer = w; vInput = v; aInput = a
            outputURL = url; didStartSession = false
        } catch {
            completion(.failure(error))
            return
        }

        recorder.startCapture(handler: { [weak self] sampleBuffer, bufferType, err in
            guard let self else { return }
            if let err { print("capture err", err); return }

            self.writerQueue.async {
                guard let writer = self.writer else { return }

                if !self.didStartSession {
                    writer.startWriting()
                    let ts = CMSampleBufferGetPresentationTimeStamp(sampleBuffer)
                    writer.startSession(atSourceTime: ts)
                    self.didStartSession = true
                    // ВАЖНО: первый сэмпл пропускаем, чтобы не попасть в гонку
                    return
                }

                // Если экспортёр не в состоянии .writing — ничего не аппендим
                guard writer.status == .writing else { return }

                switch bufferType {
                case .video:
                    if self.vInput?.isReadyForMoreMediaData == true {
                        _ = self.vInput?.append(sampleBuffer)
                    }
                case .audioApp, .audioMic:
                    if self.aInput?.isReadyForMoreMediaData == true {
                        _ = self.aInput?.append(sampleBuffer)
                    }
                @unknown default: break
                }
            }
        }, completionHandler: { err in
            if let err { completion(.failure(err)) } else { completion(.success(url)) }
        })
    }

    func stopRecording(completion: @escaping (URL?) -> Void) {
        recorder.stopCapture { [weak self] _ in
            guard let self else { completion(nil); return }
            self.writerQueue.async {
                self.vInput?.markAsFinished()
                self.aInput?.markAsFinished()
                self.writer?.finishWriting {
                    completion(self.outputURL)
                }
                self.writer = nil; self.vInput = nil; self.aInput = nil
                self.didStartSession = false
            }
        }
    }
}

import UIKit
import ReplayKit

struct BroadcastPicker: UIViewRepresentable {
    let preferredExtension: String
    func makeUIView(context: Context) -> RPSystemBroadcastPickerView {
        let v = RPSystemBroadcastPickerView(frame: .init(x: 0, y: 0, width: 10, height: 10))
       
        v.preferredExtension = preferredExtension; v.showsMicrophoneButton = true; return v
    }
    func updateUIView(_ uiView: RPSystemBroadcastPickerView, context: Context) {}
}


import AVFoundation
import SwiftUI

final class CameraRecorder: NSObject, ObservableObject, AVCaptureFileOutputRecordingDelegate {
    @Published var isRecording = false
    @Published var previewLayer = AVCaptureVideoPreviewLayer()
    private let session = AVCaptureSession()
    private let output = AVCaptureMovieFileOutput()
    private var fileURL: URL?

    override init() { super.init(); configure() }

    private func configure() {
        session.beginConfiguration(); session.sessionPreset = .high
        guard let cam = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .front), let input = try? AVCaptureDeviceInput(device: cam) else { return }
        if session.canAddInput(input) { session.addInput(input) }
        if let mic = AVCaptureDevice.default(for: .audio), let micIn = try? AVCaptureDeviceInput(device: mic), session.canAddInput(micIn) { session.addInput(micIn) }
        if session.canAddOutput(output) { session.addOutput(output) }
        previewLayer.session = session; previewLayer.videoGravity = .resizeAspectFill
        session.commitConfiguration(); session.startRunning()
    }

    func start() { guard !output.isRecording else { return }; let url = RecordingFileManager.shared.newTempURL(name: "face"); fileURL = url; output.startRecording(to: url, recordingDelegate: self); isRecording = true }
    func stop(completion: @escaping (URL?) -> Void) { guard output.isRecording else { completion(fileURL); return }; output.stopRecording(); DispatchQueue.main.asyncAfter(deadline: .now()+0.2) { completion(self.fileURL) }; isRecording = false }
    func fileOutput(_ output: AVCaptureFileOutput, didFinishRecordingTo outputFileURL: URL, from connections: [AVCaptureConnection], error: Error?) { if let error { print("face record error", error) } }
}

struct CameraPreviewView: UIViewRepresentable {
    let layer: AVCaptureVideoPreviewLayer
    func makeUIView(context: Context) -> UIView { let v = UIView(); layer.frame = .init(x: 0, y: 0, width: 1, height: 1); v.layer.addSublayer(layer); return v }
    func updateUIView(_ uiView: UIView, context: Context) { layer.frame = uiView.bounds }
}

// ───────────────────────────────────────────────────────────────────────────────
// FILE: Composer.swift — правильный PiP через два видео-трека и трансформы
import AVFoundation
import CoreGraphics
import UIKit

enum FacePosition { case topLeft, topRight, bottomLeft, bottomRight }

struct VideoComposer {
    static func addVoiceover(
           screenURL: URL,
           voiceURL: URL,
           bgVolumeOutside: Float = 0.95,   // громкость исходного звука вне речи
           bgVolumeUnder:   Float = 0.25,   // громкость под речью (дакинг)
           voiceVolume:     Float = 1.0,    // громкость голосовой дорожки
           fadeSeconds:     Double = 0.25,  // длительность фейда дакинга
           startOffset:     CMTime = .zero, // сдвиг начала голоса относительно видео
           completion: @escaping (Result<URL, Error>) -> Void
       ) {
           let sAsset = AVURLAsset(url: screenURL)
           let vAsset = AVURLAsset(url: voiceURL)
           let mix = AVMutableComposition()
           let total = sAsset.duration

           // Видеотрек
           if let vSrc = sAsset.tracks(withMediaType: .video).first,
              let vTrack = mix.addMutableTrack(withMediaType: .video, preferredTrackID: kCMPersistentTrackID_Invalid) {
               try? vTrack.insertTimeRange(.init(start: .zero, duration: total), of: vSrc, at: .zero)
               vTrack.preferredTransform = vSrc.preferredTransform
           }

           // Аудио исходника (бэкграунд)
           var bgTrack: AVMutableCompositionTrack?
           if let bgSrc = sAsset.tracks(withMediaType: .audio).first {
               bgTrack = mix.addMutableTrack(withMediaType: .audio, preferredTrackID: kCMPersistentTrackID_Invalid)
               try? bgTrack?.insertTimeRange(.init(start: .zero, duration: total), of: bgSrc, at: .zero)
           }

           // Голос
           var voiceTrack: AVMutableCompositionTrack?
           if let micSrc = vAsset.tracks(withMediaType: .audio).first {
               voiceTrack = mix.addMutableTrack(withMediaType: .audio, preferredTrackID: kCMPersistentTrackID_Invalid)
               let voiceDur = min(vAsset.duration, max(.zero, total - startOffset))
               try? voiceTrack?.insertTimeRange(.init(start: .zero, duration: voiceDur), of: micSrc, at: startOffset)
           }

           // Audio Mix с дакингом
           let audioMix = AVMutableAudioMix()
           var params: [AVMutableAudioMixInputParameters] = []

           if let bg = bgTrack {
               let p = AVMutableAudioMixInputParameters(track: bg)

               // Вне речи — базовый уровень
               p.setVolumeRamp(fromStartVolume: bgVolumeOutside, toEndVolume: bgVolumeOutside,
                               timeRange: CMTimeRange(start: .zero, duration: total))

               if let voice = voiceTrack {
                   // Диапазон речи
                   let voiceRange = CMTimeRange(start: startOffset,
                                                duration: min(vAsset.duration, max(.zero, total - startOffset)))

                   // Фейд-ин дакинга
                   let fade = CMTime(seconds: min(fadeSeconds, max(0.0, voiceRange.duration.seconds / 2)),
                                     preferredTimescale: 600)
                   if fade > .zero {
                       let inRange = CMTimeRange(start: voiceRange.start, duration: fade)
                       p.setVolumeRamp(fromStartVolume: bgVolumeOutside, toEndVolume: bgVolumeUnder, timeRange: inRange)
                   }

                   // Тело речи — удерживаем приглушение
                   let bodyStart = voiceRange.start + fade
                   let bodyDur = voiceRange.duration - fade - fade
                   if bodyDur > .zero {
                       let bodyRange = CMTimeRange(start: bodyStart, duration: bodyDur)
                       p.setVolumeRamp(fromStartVolume: bgVolumeUnder, toEndVolume: bgVolumeUnder, timeRange: bodyRange)
                   }

                   // Фейд-аут дакинга
                   if fade > .zero {
                       let outStart = voiceRange.end - fade
                       let outRange = CMTimeRange(start: outStart, duration: fade)
                       p.setVolumeRamp(fromStartVolume: bgVolumeUnder, toEndVolume: bgVolumeOutside, timeRange: outRange)
                   }
               }

               params.append(p)
           }

           if let voice = voiceTrack {
               let p = AVMutableAudioMixInputParameters(track: voice)
               // Постоянный уровень голоса на всём диапазоне его присутствия
               let voiceRange = CMTimeRange(start: startOffset,
                                            duration: min(vAsset.duration, max(.zero, total - startOffset)))
               p.setVolumeRamp(fromStartVolume: voiceVolume, toEndVolume: voiceVolume, timeRange: voiceRange)
               params.append(p)
           }

           audioMix.inputParameters = params

           // Экспорт
           let out = RecordingFileManager.shared.newTempURL(name: "export_final")
           guard let exporter = AVAssetExportSession(asset: mix, presetName: AVAssetExportPresetHighestQuality) else {
               completion(.failure(NSError(domain: "Composer", code: -10))); return
           }
           exporter.outputURL = out
           exporter.outputFileType = .mp4
           exporter.audioMix = audioMix
           exporter.exportAsynchronously {
               if exporter.status == .completed { completion(.success(out)) }
               else { completion(.failure(exporter.error ?? NSError(domain: "Composer", code: -11))) }
           }
       }
    static func compose(screenURL: URL, faceURL: URL?, position: FacePosition = .topRight, faceRatio: CGFloat = 0.22, completion: @escaping (Result<URL, Error>) -> Void) {
        guard faceURL != nil else { // если реакции нет — просто копия экрана
            let out = RecordingFileManager.shared.newTempURL(name: "export_final")
            do { try FileManager.default.copyItem(at: screenURL, to: out) ; completion(.success(out)) } catch { completion(.failure(error)) }
            return
        }
        guard let faceURL = faceURL else { return }
        
        let mix = AVMutableComposition()
        let screenAsset = AVURLAsset(url: screenURL)
        let faceAsset = AVURLAsset(url: faceURL)
        guard let sTrackSrc = screenAsset.tracks(withMediaType: .video).first else { completion(.failure(NSError(domain: "Composer", code: -1, userInfo: [NSLocalizedDescriptionKey: "Нет видео экрана"]))); return }
        let duration = screenAsset.duration
        
        // 1) Основной видеотрек (экран)
        let sTrack = mix.addMutableTrack(withMediaType: .video, preferredTrackID: kCMPersistentTrackID_Invalid)!
        try? sTrack.insertTimeRange(.init(start: .zero, duration: duration), of: sTrackSrc, at: .zero)
        let sSizeRaw = sTrackSrc.naturalSize.applying(sTrackSrc.preferredTransform)
        let screenSize = CGSize(width: abs(sSizeRaw.width), height: abs(sSizeRaw.height))
        
        // 2) Аудио с экрана (по желанию)
        if let sAud = screenAsset.tracks(withMediaType: .audio).first, let aud = mix.addMutableTrack(withMediaType: .audio, preferredTrackID: kCMPersistentTrackID_Invalid) { try? aud.insertTimeRange(.init(start: .zero, duration: duration), of: sAud, at: .zero) }
        
        // 3) Видеотрек реакции
        guard let fTrackSrc = faceAsset.tracks(withMediaType: .video).first else { completion(.failure(NSError(domain: "Composer", code: -2, userInfo: [NSLocalizedDescriptionKey: "Нет видео реакции"]))); return }
        let fTrack = mix.addMutableTrack(withMediaType: .video, preferredTrackID: kCMPersistentTrackID_Invalid)!
        try? fTrack.insertTimeRange(.init(start: .zero, duration: min(duration, faceAsset.duration)), of: fTrackSrc, at: .zero)
        
        // 4) Настройка компоновки (два слоя)
        let comp = AVMutableVideoComposition()
        comp.renderSize = screenSize
        comp.frameDuration = CMTime(value: 1, timescale: 30)
        
        let instruction = AVMutableVideoCompositionInstruction()
        instruction.timeRange = .init(start: .zero, duration: duration)
        
        let base = AVMutableVideoCompositionLayerInstruction(assetTrack: sTrack)
        base.setTransform(sTrackSrc.preferredTransform, at: .zero)
        
        let face = AVMutableVideoCompositionLayerInstruction(assetTrack: fTrack)
        
        // Геометрия PiP
        let fSizeRaw = fTrackSrc.naturalSize.applying(fTrackSrc.preferredTransform)
        let faceNatural = CGSize(width: abs(fSizeRaw.width), height: abs(fSizeRaw.height))
        let targetW = screenSize.width * faceRatio
        let scale = targetW / max(faceNatural.width, 1)
        let targetH = faceNatural.height * scale
        let margin: CGFloat = 20
        var tx: CGFloat = margin
        var ty: CGFloat = margin
        switch position {
        case .topLeft: tx = margin; ty = screenSize.height - targetH - margin
        case .topRight: tx = screenSize.width - targetW - margin; ty = screenSize.height - targetH - margin
        case .bottomLeft: tx = margin; ty = margin
        case .bottomRight: tx = screenSize.width - targetW - margin; ty = margin
        }
        // Комбинируем: базовый preferredTransform -> масштаб -> перенос
        var t = fTrackSrc.preferredTransform
        t = t.concatenating(CGAffineTransform(scaleX: scale, y: scale))
        t = t.concatenating(CGAffineTransform(translationX: tx, y: ty))
        face.setTransform(t, at: .zero)
        
        instruction.layerInstructions = [base, face] // face идёт последним — поверх
        comp.instructions = [instruction]
        
        // Экспорт
        let out = RecordingFileManager.shared.newTempURL(name: "export_final")
        guard let exporter = AVAssetExportSession(asset: mix, presetName: AVAssetExportPresetHighestQuality) else { completion(.failure(NSError(domain: "Composer", code: -3, userInfo: [NSLocalizedDescriptionKey: "Нет экспортера"]))); return }
        exporter.outputURL = out; exporter.outputFileType = .mp4; exporter.videoComposition = comp
        exporter.exportAsynchronously { if let e = exporter.error { completion(.failure(e)) } else { completion(.success(out)) } }
    }
    
}
