

import SwiftUI
import AVFoundation

struct MyRecordingsSection: View {
    let items: [RecordingItem]
    var onTapItem: (RecordingItem) -> Void
    var onViewAll: () -> Void
 
    var body: some View {
        VStack(alignment: .center, spacing: 16) {
            HStack {
                Text("My Recordings")
                    .font(.custom("Poppins-Medium", size: 20 * sizeScreen()))
                    .foregroundStyle(.white)
                Spacer()
                Text("\(items.count)")
                    .font(.custom("Poppins-Regular", size: 20 * sizeScreen()))
                    .foregroundStyle(.grayText)
            }
            .padding(.top)
            .frame(width: 312 * sizeScreen())
          
            ScrollView {
                VStack(spacing: 14) {
                    ForEach(items.prefix(3)) { item in
                        RecordingCardRow(item: item) { onTapItem(item) }
                    }
                }
                .padding(.horizontal, 16)
            }
            .frame(height: UIScreen.main.bounds.width == 375 ? 260 * sizeScreen() : 280 * sizeScreen())
            Button(action: onViewAll) {
                HStack(spacing: 8) {
                    Text("View all")
                        .foregroundStyle(.white)
                        .font(.custom("Poppins-Regular", size: 16 * sizeScreen()))
                    Image(systemName: "arrow.right")
                        .foregroundStyle(.white)
                        .font(.system(size: 14, weight: .semibold))
                }
                .font(.custom("Poppins-Medium", size: 18 * sizeScreen()))
                .padding(.horizontal, 24 * sizeScreen())
                .padding(.vertical, 12 * sizeScreen())
                .background(.black, in: Capsule())
            }
            .buttonStyle(.plain)
            .frame(maxWidth: .infinity, alignment: .center)
            .padding(.bottom, 8 * sizeScreen())
        }
       
        .padding(.vertical, UIScreen.main.bounds.width == 375 ? 35 * sizeScreen() : 14 * sizeScreen())
    }
}
struct RecordingCardRow: View {
    let item: RecordingItem
    var onTap: () -> Void
    private var url: URL { item.composedURL ?? item.screenURL }
    
    var body: some View {
        Button(action: onTap) {
            Image("buttonOverlay")
                .resizable()
                .frame(width: 312 * sizeScreen(), height: 88 * sizeScreen())
                .overlay(
                    HStack(spacing: 12) {
                        ThumbnailView(url: url)
                            .clipped()
                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                Text(displayName(for: url))
                                    .font(.custom("Poppins-Medium", size: 16 * sizeScreen()))
                                    .foregroundStyle(.white)
                                Spacer()
                                
                                Text(dateBadgeText(for: url))
                                    .foregroundStyle(.white)
                                    .font(.custom("Poppins-Light", size: 12 * sizeScreen()))
                                    .frame(width: 66 * sizeScreen(), height: 26 * sizeScreen())
                                    .background(Capsule().fill(Color.gray.opacity(0.5)))
                                
                            }
                            .frame(width: 200 * sizeScreen())
                            HStack(spacing: 12) {
                                Text(videoDuration(for: url))
                                    .font(.custom("Poppins-Light", size: 16 * sizeScreen()))
                                    .foregroundStyle(.grayText)
                                Text(fileSizeString(for: url))
                                    .font(.custom("Poppins-Light", size: 16 * sizeScreen()))
                                    .foregroundStyle(.grayText)
                            }
                            .font(.custom("Poppins-Regular", size: 14 * sizeScreen()))
                            .foregroundStyle(.white.opacity(0.7))
                        }
                        
                        Spacer()
                        
                        
                    }
                        .padding(14)
                )
            
        }
        .buttonStyle(.plain)
    }
    private func fileSizeString(for url: URL) -> String {
        let size = (try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
        let mb = Double(size) / (1024 * 1024)
        return String(format: "%.2f MB", mb)
    }
    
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
struct ThumbnailView: View {
        let url: URL
        @State private var image: UIImage?

        var body: some View {
            ZStack {
                if let image {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                        .frame(width: 72 * sizeScreen(), height: 72 * sizeScreen())
                        
                } else {
                    ZStack {
                        Color.black.opacity(0.85)
                        Image(systemName: "video.fill")
                            .font(.system(size: 30, weight: .medium))
                            .foregroundStyle(.white.opacity(0.9))
                    }
                    .frame(width: 72 * sizeScreen(), height: 72 * sizeScreen())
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
struct MyRecordingsView: View {
    var onOpen: (URL) -> Void = { _ in }
    @State private var showRecodr = false
    @State private var composedURL: URL?
    @State private var showPreview = false
    @State private var previewURL: URL?
    @ObservedObject var store: RecordingStore
    var onShare: ([URL]) -> Void
    @Environment(\.presentationMode) var presentationMode
    @State private var shareItems: [Any] = []
    @State private var showShareSheet = false
    @State private var isSelecting = false
    @State private var selected = Set<RecordingItem.ID>()
    @State private var confirmDelete = false
    @State private var sharePayload: SharePayload?
    var body: some View {
        ZStack {
            if UIScreen.main.bounds.width == 375 {
                Image("backgroundImage").resizable().ignoresSafeArea()
            } else {
                Image("backgroundImage").resizable().scaledToFill().ignoresSafeArea()
            }

            VStack(spacing: 0) {
                HStack {
                    Image("backButton")
                        .resizable()
                        .frame(width: 24 * sizeScreen(), height: 24 * sizeScreen())
                        .onTapGesture { presentationMode.wrappedValue.dismiss() }

                    Spacer()

                    Text("My Recordings")
                        .foregroundStyle(.white)
                        .font(.custom("Poppins-Light", size: 24 * sizeScreen()))

                    Spacer()

                    if isSelecting {
                        Button("Cancel") {
                            isSelecting = false
                            selected.removeAll()
                        }
                        .font(.custom("Poppins-Regular", size: 18 * sizeScreen()))
                        .foregroundStyle(.grayText)
                    } else {
                        Text("\(store.items.count)")
                            .font(.custom("Poppins-Regular", size: 20 * sizeScreen()))
                            .foregroundStyle(.grayText)
                    }
                }
                .padding()
                .padding(.top, UIScreen.main.bounds.width == 375 ? 5 * sizeScreen() : 30 * sizeScreen())

              
                ScrollView {
                    LazyVStack(spacing: 12) {
                        ForEach(store.items) { item in
                            let isSel = selected.contains(item.id)
                            RecordRow(
                                item: item,
                                isSelected: isSel,         
                                onTap: {
                                    if isSelecting {
                                        toggle(item)
                                    } else {
                                        let url = item.composedURL ?? item.screenURL
                                        if FileManager.default.fileExists(atPath: url.path) {
                                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
                                                onOpen(url)
                                            }
                                        } else {
                                            print("[MyRecordings] Missing file:", url.lastPathComponent)
                                            store.reload()
                                        }
                                    }
                                }
                            )
                        }
                        .padding(.horizontal, 16)
                    }
                    .padding(.vertical, 8)
                }
                Image("picker_bg")
                    .resizable()
                    .frame(width: 360 * sizeScreen(), height: 80 * sizeScreen())
                    .overlay(
                        HStack {
                            if isSelecting {
                                Button {
                                    confirmDelete = true
                                } label: {
                                    Image("trashIcon")
                                        .resizable()
                                        .frame(width: 48 * sizeScreen(), height: 48 * sizeScreen())
                                }
                                .disabled(selected.isEmpty)
                            }

                            Spacer()

                            VStack(alignment: .leading) {
                                Text("Selected recordings: \(selected.count)")
                                    .font(.custom("Poppins-Medium", size: 16 * sizeScreen()))
                                    .foregroundStyle(.white.opacity(0.9))
                            }

                            Spacer()

                            if isSelecting {
                                Button {
                                    let urls = store.items
                                        .filter { selected.contains($0.id) }
                                        .map { $0.composedURL ?? $0.screenURL }
                                    let fm = FileManager.default
                                    let existing = urls.filter { fm.fileExists(atPath: $0.path) }
                                    guard !existing.isEmpty else {
                                        print("[Share] no existing files")
                                        return
                                    }
                                    existing.forEach {
                                        let sz = (try? $0.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
                                        print("[Share] file:", $0.lastPathComponent, "size:", sz)
                                    }
                                    let sources: [Any] = existing.map { MovieShareItemSource(url: $0) }

                                    presentShareController(sources)

                                    isSelecting = false
                                    selected.removeAll()
                                } label: {
                                    Image("shareIcon")
                                        .resizable()
                                        .frame(width: 48 * sizeScreen(), height: 48 * sizeScreen())
                                }
                                .disabled(selected.isEmpty)
                            } else {
                                // enter select mode
                                Button("Select") {
                                    isSelecting = true
                                }
                                .font(.custom("Poppins-SemiBold", size: 16 * sizeScreen()))
                                .padding(.horizontal, 18)
                                .padding(.vertical, 10)
                                .background(Color.blue, in: Capsule())
                                .foregroundStyle(.white)
                            }
                            NavigationLink(isActive: $showRecodr) {
                                if let url = composedURL {
                                    RecordingPreviewView(url: url) {
                                        showRecodr = false
                                    }
                                    .navigationBarBackButtonHidden()
                                    .environmentObject(store) 
                                } else {
                                    EmptyView()
                                }
                            } label: { EmptyView() }
                            .hidden()
                        }
                        .padding(.horizontal)
                    
                    )
                    .padding(.bottom, 20 * sizeScreen())
            }
        }
        .sheet(isPresented: $showShareSheet) {
            NewShareSheet(items: shareItems)
        }
        .confirmationDialog("Delete selected?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Delete", role: .destructive) {
                let toRemove = store.items.filter { selected.contains($0.id) }
                delete(items: toRemove)
                selected.removeAll()
                isSelecting = false
            }
            Button("Cancel", role: .cancel) { }
        }
    }
    func presentShareController(_ items: [Any]) {
        guard let root = UIApplication.shared.connectedScenes
            .compactMap({ $0 as? UIWindowScene })
            .flatMap({ $0.windows })
            .first(where: { $0.isKeyWindow })?
            .rootViewController else { return }
        let vc = UIActivityViewController(activityItems: items, applicationActivities: nil)
        root.present(vc, animated: true)
    }
    private func toggle(_ item: RecordingItem) {
        if selected.contains(item.id) { selected.remove(item.id) }
        else { selected.insert(item.id) }
    }

    private func delete(items: [RecordingItem]) {
        let fm = FileManager.default
        for it in items {
            try? fm.removeItem(at: it.composedURL ?? it.screenURL)
            if let face = it.faceURL { try? fm.removeItem(at: face) }
        }
        store.reload()
    }
}


struct RecordRow: View {
    let item: RecordingItem
    let isSelected: Bool
    var onTap: () -> Void

    private var url: URL { item.composedURL ?? item.screenURL }

    var body: some View {
        Button(action: onTap) {
            Image("recordRow")
                .resizable()
                .frame(width: 360 * sizeScreen(), height: 88 * sizeScreen())
                .overlay(
                    HStack(spacing: 12) {
                        ThumbnailView(url: url).clipped()

                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                Text(displayName(for: url))
                                    .font(.custom("Poppins-Medium", size: 16 * sizeScreen()))
                                    .foregroundStyle(.white)
                                Spacer()
                                if isSelected {
                                    Text("Selected")
                                        .foregroundStyle(.white)
                                        .font(.custom("Poppins-Light", size: 12 * sizeScreen()))
                                        .frame(width: 66 * sizeScreen(), height: 26 * sizeScreen())
                                        .background(Capsule().fill(Color.blue))
                                } else {
                                    Text(dateBadgeText(for: url))
                                        .foregroundStyle(.white)
                                        .font(.custom("Poppins-Light", size: 12 * sizeScreen()))
                                        .frame(width: 66 * sizeScreen(), height: 26 * sizeScreen())
                                        .background(Capsule().fill(Color.gray.opacity(0.5)))
                                }
                            }
                            .frame(width: 248 * sizeScreen())

                            HStack(spacing: 12) {
                                Text(videoDuration(for: url))
                                Text(fileSizeString(for: url))
                            }
                            .font(.custom("Poppins-Light", size: 16 * sizeScreen()))
                            .foregroundStyle(.grayText)
                        }

                        Spacer()
                    }
                    .padding(14)
                )
        }
        .buttonStyle(.plain)
    }
    private func fileSizeString(for url: URL) -> String {
        let size = (try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
        let mb = Double(size) / (1024 * 1024)
        return String(format: "%.2f MB", mb)
    }
    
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
extension Notification.Name {
    static let playRecording = Notification.Name("playRecording")
}

struct NewShareSheet: UIViewControllerRepresentable {
    let items: [Any]                 // сюда передаём [URL]
    var completion: (() -> Void)? = nil

    func makeUIViewController(context: Context) -> UIActivityViewController {
        let vc = UIActivityViewController(activityItems: items, applicationActivities: nil)
        vc.completionWithItemsHandler = { _,_,_,_ in completion?() }
        return vc
    }
    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}
// обёртка под .sheet(item:)
struct SharePayload: Identifiable {
    let id = UUID()
    let urls: [URL]
}

func prepareShareURLs(_ urls: [URL]) -> [URL] {
    let fm = FileManager.default
    let base = fm.temporaryDirectory.appendingPathComponent("share", isDirectory: true)
    // чистим старые копии
    try? fm.removeItem(at: base)
    try? fm.createDirectory(at: base, withIntermediateDirectories: true)

    return urls.compactMap { src in
        let dst = base.appendingPathComponent(src.lastPathComponent)
        do {
            // если вдруг совпало имя — добавим суффикс
            let final = fm.fileExists(atPath: dst.path)
                ? base.appendingPathComponent(UUID().uuidString + "_" + src.lastPathComponent)
                : dst
            try? fm.removeItem(at: final)
            try fm.copyItem(at: src, to: final)

            // снимем защиту на всякий случай
            try? fm.setAttributes([.protectionKey: FileProtectionType.none], ofItemAtPath: final.path)
            return final
        } catch {
            print("[Share] copy error:", error, "for", src.lastPathComponent)
            return nil
        }
    }
}
import UIKit
import LinkPresentation

final class MovieShareItemSource: NSObject, UIActivityItemSource {
    private let sourceURL: URL
    private let filename: String

    init(url: URL) {
        self.sourceURL = url
        self.filename = url.lastPathComponent
        super.init()
    }

    // placeholder обязателен, здесь можно вернуть просто строку
    func activityViewControllerPlaceholderItem(_ activityViewController: UIActivityViewController) -> Any {
        return filename
    }

    // реальный объект для каждой активити: копируем исходник в /tmp и отдаём этот URL
    func activityViewController(
        _ activityViewController: UIActivityViewController,
        itemForActivityType activityType: UIActivity.ActivityType?
    ) -> Any {
        let fm = FileManager.default
        let base = fm.temporaryDirectory.appendingPathComponent("share-\(UUID().uuidString)", isDirectory: true)
        try? fm.createDirectory(at: base, withIntermediateDirectories: true)
        var dst = base.appendingPathComponent(filename)

        // на всякий случай уникализируем имя
        if fm.fileExists(atPath: dst.path) {
            dst = base.appendingPathComponent(UUID().uuidString + "_" + filename)
        }

        do {
            try fm.copyItem(at: sourceURL, to: dst)
            // снимем защиту файла, если вдруг она унаследовалась
            try? fm.setAttributes([.protectionKey: FileProtectionType.none], ofItemAtPath: dst.path)
        } catch {
            print("[Share] copy error:", error.localizedDescription)
        }
        return dst
    }

    func activityViewController(_ activityViewController: UIActivityViewController,
                                subjectForActivityType activityType: UIActivity.ActivityType?) -> String {
        filename
    }

    @available(iOS 13.0, *)
    func activityViewControllerLinkMetadata(_ activityViewController: UIActivityViewController) -> LPLinkMetadata? {
        let md = LPLinkMetadata()
        md.title = filename
        return md
    }
}
