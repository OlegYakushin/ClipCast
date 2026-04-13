//
//  RecordingFileManager.swift
//  ScreenRecorder
//
//  Created by Oleg Yakushin on 25/8/25.
//

import Foundation

struct RecordingItem: Identifiable, Hashable {
    let id = UUID()
    let createdAt: Date
    let screenURL: URL
    let faceURL: URL?
    let composedURL: URL?
    var title: String { DateFormatter.localizedString(from: createdAt, dateStyle: .medium, timeStyle: .short) }
}

final class RecordingStore: ObservableObject {
    @Published var items: [RecordingItem] = []
    init() { reload() }
    func reload() { items = RecordingFileManager.shared.loadAll() }
    func add(_ item: RecordingItem) { items.insert(item, at: 0) }
    func delete(_ itemsToDelete: [RecordingItem]) {
         let fm = FileManager.default
         for it in itemsToDelete {
             try? fm.removeItem(at: it.composedURL ?? it.screenURL)
             if let face = it.faceURL { try? fm.removeItem(at: face) }
         }
         let ids = Set(itemsToDelete.map(\.id))
         items.removeAll { ids.contains($0.id) }
        reload()
     }
}

import Foundation

final class RecordingFileManager {
    static let shared = RecordingFileManager(); private init() {}

    private let appGroupID = "group.screenrecorder.stephen"

    var documentsDir: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Recordings", isDirectory: true)
            .ensureDir()
    }

    var appGroupDir: URL {
        FileManager.default
            .containerURL(forSecurityApplicationGroupIdentifier: appGroupID)!
            .appendingPathComponent("Recordings", isDirectory: true)
            .ensureDir()
    }

    func newTempURL(name: String, ext: String = "mp4", useAppGroup: Bool = false) -> URL {
        let dir = useAppGroup ? appGroupDir : documentsDir
        return dir.appendingPathComponent("\(name)_\(UUID().uuidString).\(ext)")
    }

    func loadAll() -> [RecordingItem] {
        let keys: Set<URLResourceKey> = [.creationDateKey]
        let urls = (list(dir: documentsDir, keys: keys) + list(dir: appGroupDir, keys: keys))
            .filter { $0.pathExtension.lowercased() == "mp4" }

        // newest first
        let sorted = urls.sorted { lhs, rhs in
            let ld = (try? lhs.resourceValues(forKeys: keys).creationDate) ?? .distantPast
            let rd = (try? rhs.resourceValues(forKeys: keys).creationDate) ?? .distantPast
            return ld ?? .distantPast > rd ?? .distantPast
        }

        return sorted.map { url in
            let isFinal = url.lastPathComponent.contains("_final")
            let created = (try? url.resourceValues(forKeys: keys).creationDate) ?? Date()
            return RecordingItem(
                createdAt: created,
                screenURL: url,          // для raw и для composed кладём сам URL
                faceURL: nil,
                composedURL: isFinal ? url : nil
            )
        }
    }

    private func list(dir: URL, keys: Set<URLResourceKey>) -> [URL] {
        (try? FileManager.default.contentsOfDirectory(
            at: dir,
            includingPropertiesForKeys: Array(keys),
            options: [.skipsHiddenFiles]
        )) ?? []
    }
}

private extension URL {
    func ensureDir() -> URL {
        var isDir: ObjCBool = false
        if !FileManager.default.fileExists(atPath: path, isDirectory: &isDir) {
            try? FileManager.default.createDirectory(at: self, withIntermediateDirectories: true)
        }
        return self
    }
}

