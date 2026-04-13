//
//  HomeView.swift
//  ClipCast
//
//  Created by Oleg Yakushin on 26/8/25.
//

import SwiftUI

struct HomeView: View {
    @State private var tempEphemeralURL: URL?
    @State private var showSource = false
    @State private var showGrid = false
    @State private var pickFromGallery = false
    @State private var editorHubURL: URL?
    @State private var showBroadcastStarter = false
    @State private var watcher: DirectoryWatcher?
    @EnvironmentObject var store: RecordingStore
    @State private var isRecording = false
    @State private var usingBroadcast = false
    @State private var pendingScreenURL: URL?
    @State private var showReaction = false
    @State private var composedURL: URL?
    @State private var shareURL: URL?
    @State private var facePosition: FacePosition = .topRight
    @State private var showAllMyRecordings = false
    @State private var showShareSheet = false
    @State private var showRecodr = false
    @State private var selectedShareURLs: [URL] = []
    private let broadcastExtensionBundleID = "stephen.screenrecorder.com.ScreenRecoerderBroadcast"

    var body: some View {
        NavigationView {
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
       
                VStack(spacing: 16) {
                    HStack {
                        Color.clear
                            .frame(width: 24 * sizeScreen(), height: 24 * sizeScreen())
                            .padding(.vertical)
                   
                        Text("- Hi! 👋 Go record?")
                            .foregroundStyle(.white)
                            .font(.custom("Poppins-Light", size: 24 * sizeScreen()))
                        Spacer()
                        NavigationLink(destination: SettingsView().navigationBarBackButtonHidden()) {
                        Image("settImage")
                            .resizable()
                            .frame(width: 24 * sizeScreen(), height: 24 * sizeScreen())
                            .padding(.vertical)
                          
                            }
                        
                    }
                    .padding()
                    HStack {
                        Image("faceImage")
                            .resizable()
                            .frame(width: 176 * sizeScreen(), height: 152 * sizeScreen())
                            .onTapGesture { showSource = true }
                        Image("comImage")
                            .resizable()
                            .frame(width: 176 * sizeScreen(), height: 152 * sizeScreen())
                            .onTapGesture { showSource = true }
                    }
                    if isRecording {
                        Image("recordImage")
                            .resizable()
                            .frame(width: 360 * sizeScreen(), height: 418 * sizeScreen())
                    } else {
                        if store.items.isEmpty {
                            Image("emptyImage")
                                .resizable()
                                .frame(width: 360 * sizeScreen(), height: 418 * sizeScreen())
                             
                        } else {
                            Image("recordingsList")
                                .resizable()
                                .frame(width: 360 * sizeScreen(), height: 418 * sizeScreen())
                                .overlay(
                                    MyRecordingsSection(
                                        items: store.items,
                                        onTapItem: { item in
                                            composedURL = item.composedURL ?? item.screenURL
                                            showRecodr = true
                                            
                                        },
                                        onViewAll: {
                                            showAllMyRecordings = true
                                          
                                        }
                                    ).padding(.horizontal)
                                )
                        }
                    }
                
                    Image("picker_bg")
                        .resizable()
                        .frame(width: 360 * sizeScreen(), height: 80 * sizeScreen())
                        .overlay(
                            BroadcastStartStopButton(
                                preferredExtension: broadcastExtensionBundleID,
                                offIcon: "offIcon",
                                onIcon:  "onIcon",
                                leftSize: .init(width: 48 * sizeScreen(), height: 48 * sizeScreen()),
                                isRecording: $isRecording,
                                onStarted: {
                                },
                                onStopped: {
                                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.7) {
                                        pickLatestFromAppGroup()
                                        store.reload()
                                    }
                                }
                            )
                            .padding(.horizontal))
                    NavigationLink(
                        isActive: $showGrid,
                        destination: {
                            SelectVideoGrid(
                                urls: store.items.compactMap { $0.composedURL ?? $0.screenURL }
                            ) { url in
                                composedURL = url
                                showGrid = false
                                showRecodr = true
                            }.navigationBarBackButtonHidden()
                        },
                        label: {
                            EmptyView()
                        }
                    )
                    NavigationLink(isActive: $showRecodr) {
                        if let url = composedURL {
                            RecordingPreviewView(url: url) {
                                // onBack — экран превью закрывается
                                if let tmp = tempEphemeralURL, tmp == url {
                                    try? FileManager.default.removeItem(at: tmp)
                                    tempEphemeralURL = nil
                                }
                                showRecodr = false
                            }
                            .navigationBarBackButtonHidden()
                            .environmentObject(store)
                        } else {
                            EmptyView()
                        }
                    } label: { EmptyView() }
                    .hidden()
                    NavigationLink(
                        isActive: $showAllMyRecordings,
                        destination: {
                            MyRecordingsView(
                                onOpen: { url in
                                    composedURL = url
                                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
                                        showRecodr = true
                                    }
                                }, store: store,
                                onShare: { urls in
                                    shareURL = nil
                                    selectedShareURLs = urls
                                    showShareSheet = true
                                }
                                 )
                                 .environmentObject(store)
                                 .navigationBarBackButtonHidden()
                        },
                        label: { EmptyView() }
                    )
                    .sheet(isPresented: $showShareSheet) {
                        ShareSheet(items: selectedShareURLs)
                    }
                }
                .blur(radius: showSource ? 10 : 0)
                .animation(.easeInOut(duration: 0.2), value: showSource)
                
                if showSource {
                       Color.black.opacity(0.35)
                           .ignoresSafeArea()
                           .onTapGesture {
                               withAnimation(.spring(response: 0.35, dampingFraction: 0.9)) {
                                   showSource = false
                               }
                           }
                           .transition(.opacity)

                       VideoSourceSheet(
                           onClose: {
                               withAnimation(.spring(response: 0.35, dampingFraction: 0.9)) {
                                   showSource = false
                               }
                           },
                           onMyRecordings: {
                               showSource = false
                               showGrid = true
                           },
                           onGallery: {
                               showSource = false
                               pickFromGallery = true
                           }
                       )
                       .transition(.move(edge: .bottom).combined(with: .opacity))
                       .zIndex(1)
                   }
        }
        }
        .onAppear {
            let dir = RecordingFileManager.shared.appGroupDir
            watcher = DirectoryWatcher(url: dir) {
                if let url = try? FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: [.creationDateKey])
                    .filter({ $0.pathExtension == "mp4" })
                    .sorted(by: {
                        let a = (try? $0.resourceValues(forKeys: [.creationDateKey]).creationDate) ?? .distantPast
                        let b = (try? $1.resourceValues(forKeys: [.creationDateKey]).creationDate) ?? .distantPast
                        return a ?? .distantPast > b ?? .distantPast
                    }).first {
                    pendingScreenURL = url
                    showReaction = true
                }
            }
        }
        .sheet(isPresented: $pickFromGallery) {
            VideoPicker { pickedURL in
                importFromGallery(pickedURL)
            }
        }
        .sheet(item: Binding(get: { shareURL }, set: { shareURL = $0 })) { url in ShareSheet(items: [url]) }
        .sheet(isPresented: $showBroadcastStarter) {
            BroadcastStarterView(
                preferredExtension: broadcastExtensionBundleID,
                onStarted: {
                    isRecording = true
                    showBroadcastStarter = false
                },
                onError: { err in
                    isRecording = false
                    showBroadcastStarter = false
                    print("broadcast start err:", err)
                }
            )
        }
    }
    private func importFromGallery(_ sourceURL: URL) {
        let ext = sourceURL.pathExtension.isEmpty ? "mp4" : sourceURL.pathExtension
        let tmp = FileManager.default.temporaryDirectory
            .appendingPathComponent("gallery_temp_\(UUID().uuidString)")
            .appendingPathExtension(ext)

        do {
            try FileManager.default.copyItem(at: sourceURL, to: tmp)
            // Открываем в превью как обычно
            composedURL = tmp
            tempEphemeralURL = tmp
            showRecodr = true
        } catch {
            print("[Import] copy to temp error:", error)
        }
    }
    private func pickLatestFromAppGroup() {
        let dir = RecordingFileManager.shared.appGroupDir
        let fm = FileManager.default
        let keys: Set<URLResourceKey> = [.creationDateKey]

        do {
            let urls = try fm.contentsOfDirectory(
                at: dir,
                includingPropertiesForKeys: Array(keys),
                options: [.skipsHiddenFiles]
            )
            let latest = urls
                .filter { $0.pathExtension.caseInsensitiveCompare("mp4") == .orderedSame }
                .max(by: { lhs, rhs in
                    let ld = (try? lhs.resourceValues(forKeys: keys).creationDate) ?? .distantPast
                    let rd = (try? rhs.resourceValues(forKeys: keys).creationDate) ?? .distantPast
                    return ld < rd
                })

            guard let url = latest else { return }
            pendingScreenURL = url
            showReaction = true
        } catch {
            print("pickLatestFromAppGroup error:", error)
        }
    }

    private func compose(screenURL: URL, faceURL: URL?) {
        VideoComposer.compose(screenURL: screenURL, faceURL: faceURL, position: facePosition) { res in
            switch res {
            case .success(let out):
                store.add(.init(createdAt: Date(), screenURL: screenURL, faceURL: faceURL, composedURL: out))
                composedURL = out
            case .failure(let e): print("compose err", e)
            }
        }
    }
}

struct VideoSourceSheet: View {
    var onClose: () -> Void
    var onMyRecordings: () -> Void
    var onGallery: () -> Void

    var body: some View {
        VStack {
            Spacer()
Image("sourceOverlay")
                .resizable()
                .frame(width: 390 * sizeScreen(), height: 364 * sizeScreen())
                .overlay (
            VStack(spacing: 16) {
                
                RoundedRectangle(cornerRadius: 3)
                    .frame(width: 40 * sizeScreen(), height: 4 * sizeScreen())
                    .opacity(0.4)
                    .padding(.top, 8)
                HStack {
                    VStack(alignment: .leading) {
                        Text("Select video source")
                            .foregroundStyle(.white)
                            .font(.custom("Poppins-Medium", size: 20 * sizeScreen()))
                        Text("Add face reaction to videos.")
                            .foregroundStyle(.grayText)
                            .font(.custom("Poppins-light", size: 16 * sizeScreen()))
                    }
                    Spacer()
                    Image("closeOverlay")
                        .onTapGesture {
                            onClose()
                        }
                }

                SheetRow(
                    systemIcon: "display",
                    title: "recImage",
                    subtitle: "Inside the application",
                    action: onMyRecordings
                )

                SheetRow(
                    systemIcon: "photo.on.rectangle",
                    title: "galleryImage",
                    subtitle: "Import from phone",
                    action: onGallery
                )
            }
            .padding(16)
            .padding(.horizontal, 12 * sizeScreen())
            .padding(.bottom, 40 * sizeScreen())
            )
        }
        .ignoresSafeArea(edges: .bottom)
    }
}

struct SheetRow: View {
    let systemIcon: String
    let title: String
    let subtitle: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(title)
                .resizable()
                .frame(width: 342 * sizeScreen(), height: 88 * sizeScreen())
                
        }
        .buttonStyle(.plain)
    }
}
