//
//  SelectVideoGrid.swift
//  ScreenRecorder
//
//  Created by Oleg Yakushin on 27/8/25.
//

import SwiftUI
import AVFoundation
import PhotosUI
import UniformTypeIdentifiers

struct SelectVideoGrid: View {
    @Environment(\.dismiss) private var dismiss
    let urls: [URL]
    let onPicked: (URL) -> Void
    @State private var selected: URL?
    @State private var navSelection: URL?   
    private let columns = [GridItem(.flexible(), spacing: 12),
                           GridItem(.flexible(), spacing: 12)]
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

            VStack {
                HStack {
                    Image("backButton")
                        .resizable().frame(width: 24 * sizeScreen(), height: 24 * sizeScreen())
                        .onTapGesture { dismiss() }
                    Spacer()
                    Text("Select video")
                        .foregroundStyle(.white)
                        .font(.custom("Poppins-Light", size: 24 * sizeScreen()))
                    Spacer()
                    Color.clear.frame(width: 24, height: 24)
                }
                .padding().padding(.top, 30 * sizeScreen())

                ScrollView {
                    if urls.isEmpty {
                         Text("No video")
                             .foregroundStyle(.white)
                             .font(.custom("Poppins-Light", size: 18 * sizeScreen()))
                             .frame(maxWidth: .infinity, maxHeight: .infinity)
                             .padding(.top, 50)
                    } else {
                        LazyVGrid(columns: columns, spacing: 12) {
                            ForEach(urls, id: \.self) { url in
                                RecordingTile(url: url, isSelected: selected == url)
                                    .contentShape(Rectangle())
                                    .onTapGesture {
                                        selected = url
                                        onPicked(url)
                                    }
                            }
                            
                        }
                        .padding(12)
                    }
                }
            }
        }
    }
}

private struct RecordingTile: View {
    let url: URL
    let isSelected: Bool

    var body: some View {
        Image("recordCard")
            .resizable()
            .frame(width: 176 * sizeScreen(), height: 243 * sizeScreen())
            .overlay(
                ZStack(alignment: .topLeading) {
                    
                    
                    
                    
                    if isSelected {
                        HStack {
                            Spacer()
                            Text("Selected")
                                .foregroundStyle(.white)
                                .font(.custom("Poppins-Light", size: 12 * sizeScreen()))
                                .padding(.horizontal, 15 * sizeScreen()).padding(.vertical, 10 * sizeScreen())
                                .background(Capsule().fill(Color.blue))
                                .padding(10)
                        }
                        .zIndex(10)
                    } else {
                        
                        
                        HStack {
                            Spacer()
                            Text(dateBadgeText(for: url))
                                .foregroundStyle(.white)
                                .font(.custom("Poppins-Light", size: 12 * sizeScreen()))
                                .padding(.horizontal, 15 * sizeScreen()).padding(.vertical, 10 * sizeScreen())
                                .background(Capsule().fill(Color.gray.opacity(0.5)))
                                .padding(10)
                        }
                        .zIndex(10)
                    }
                    
                    VStack {
                        VideoThumbnailView(url: url)
                            .clipped()
                        
                        VStack(alignment: .leading, spacing: 4) {
                            Spacer()
                            Text(displayName(for: url))
                                .foregroundStyle(.white)
                                .font(.custom("Poppins-Medium", size: 16 * sizeScreen()))
                            
                            HStack(spacing: 12) {
                                Text(videoDuration(for: url))
                                    .foregroundStyle(.white)
                                    .font(.custom("Poppins-Light", size: 16 * sizeScreen()))
                                    .foregroundStyle(.grayText)
                                Text(fileSizeString(for: url))
                                    .foregroundStyle(.white)
                                    .font(.custom("Poppins-Light", size: 16 * sizeScreen()))
                                    .foregroundStyle(.grayText)
                            }
                            .font(.footnote)
                            .opacity(0.85)
                        }
                        
                    }
                    .padding()
                }
    )
    }

    // MARK: - Helpers

    private func displayName(for url: URL) -> String {
        url.deletingPathExtension().lastPathComponent.isEmpty ? "Recording" :
        url.deletingPathExtension().lastPathComponent
    }

    private func dateBadgeText(for url: URL) -> String {
        let date = (try? url.resourceValues(forKeys: [.creationDateKey]).creationDate) ?? nil
        guard let date else { return "" }
        if Calendar.current.isDateInToday(date) { return "Today" }
        let df = DateFormatter()
        df.locale = .current
        df.setLocalizedDateFormatFromTemplate("MMM d")
        return df.string(from: date)
    }

    private func fileSizeString(for url: URL) -> String {
        let size = (try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
        let mb = Double(size) / (1024 * 1024)
        return String(format: "%.2f MB", mb)
    }

    private func videoDuration(for url: URL) -> String {
        let asset = AVAsset(url: url)
        let secs = CMTimeGetSeconds(asset.duration)
        guard secs.isFinite, secs > 0 else { return "00:00" }
        let h = Int(secs) / 3600
        let m = (Int(secs) % 3600) / 60
        let s = Int(secs) % 60
        if h > 0 {
            return String(format: "%d:%02d:%02d", h, m, s)
        } else {
            return String(format: "%02d:%02d", m, s)
        }
    }
}

final class ThumbnailCache {
    static let shared = NSCache<NSURL, UIImage>()
}

struct VideoThumbnailView: View {
    let url: URL
    @State private var image: UIImage?

    var body: some View {
        ZStack {
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
                    .frame(width: 160 * sizeScreen(), height: 160 * sizeScreen())
                    
            } else {
                ZStack {
                    Color.black.opacity(0.85)
                    Image(systemName: "video.fill")
                        .font(.system(size: 30, weight: .medium))
                        .foregroundStyle(.white.opacity(0.9))
                }
                .frame(width: 160 * sizeScreen(), height: 160 * sizeScreen())
                .onAppear { loadThumbnail() }
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    private func loadThumbnail() {
        let nsurl = url as NSURL
        if let cached = ThumbnailCache.shared.object(forKey: nsurl) {
            self.image = cached
            return
        }
        DispatchQueue.global(qos: .userInitiated).async {
            let asset = AVAsset(url: url)
            let gen = AVAssetImageGenerator(asset: asset)
            gen.appliesPreferredTrackTransform = true

            let total = CMTimeGetSeconds(asset.duration)
            let t = CMTime(seconds: min(max(total * 0.1, 0.1), max(total - 0.1, 0.1)),
                           preferredTimescale: 600)

            var cgImage: CGImage?
            do {
                cgImage = try gen.copyCGImage(at: t, actualTime: nil)
            } catch {
                cgImage = nil
            }

            if let cgImage {
                let ui = UIImage(cgImage: cgImage)
                ThumbnailCache.shared.setObject(ui, forKey: nsurl)
                DispatchQueue.main.async { self.image = ui }
            }
        }
    }
}
