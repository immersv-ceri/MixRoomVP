// LauncherView.swift
// 2D glass-pane launcher – stream browser + local file import.

import SwiftUI

/// The initial window the user sees. Two entry paths:
///   1. Tap a stream tile → opens immersive space with CDN HLS content
///   2. Tap "Open File"   → file picker for sideloaded MV-HEVC
struct LauncherView: View {

    @Environment(AppModel.self) private var appModel
    @Environment(\.openImmersiveSpace) private var openImmersiveSpace
    @Environment(\.dismissImmersiveSpace) private var dismissImmersiveSpace
    @Environment(\.dismissWindow) private var dismissWindow

    @State private var catalog: [CDNStreamLoader.StreamEntry] = []
    @State private var isLoadingCatalog = false
    @State private var showFilePicker = false
    @State private var errorMessage: String?

    private let streamLoader = CDNStreamLoader()

    var body: some View {
        NavigationStack {
            ZStack {
                // Background gradient – MixRoom brand colours.
                LinearGradient(
                    colors: [
                        Color(red: 0.04, green: 0.04, blue: 0.06),
                        Color(red: 0.12, green: 0.06, blue: 0.20)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .ignoresSafeArea()

                VStack(spacing: 24) {
                    header
                    streamGrid
                    localFileButton
                    if let err = errorMessage {
                        errorBanner(err)
                    }
                }
                .padding(32)
            }
            .navigationTitle("")
            .toolbar(.hidden, for: .navigationBar)
        }
        .task { await loadCatalog() }
        .overlay {
            LocalMediaPicker(isPresented: $showFilePicker) { url in
                Task { await startPlayback(.local(url: url)) }
            }
        }
    }

    // MARK: – Header

    private var header: some View {
        VStack(spacing: 8) {
            Text("MixRoom")
                .font(.system(size: 42, weight: .bold, design: .rounded))
                .foregroundStyle(
                    LinearGradient(
                        colors: [
                            Color(red: 0.96, green: 0.65, blue: 0.14),  // amber
                            Color(red: 0.48, green: 0.18, blue: 0.75)   // violet
                        ],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                )

            Text("Immersive Spatial Video")
                .font(.title3)
                .foregroundColor(.secondary)
        }
    }

    // MARK: – Stream grid

    private var streamGrid: some View {
        Group {
            if isLoadingCatalog {
                ProgressView("Loading streams…")
                    .frame(maxWidth: .infinity, minHeight: 120)
            } else if catalog.isEmpty {
                ContentUnavailableView(
                    "No Streams",
                    systemImage: "tv.slash",
                    description: Text("Connect to TheMixRoom CDN or open a local file.")
                )
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    LazyHStack(spacing: 16) {
                        ForEach(catalog) { entry in
                            StreamTileView(entry: entry) {
                                Task { await playStream(entry) }
                            }
                        }
                    }
                    .padding(.horizontal, 4)
                }
                .frame(height: 180)
            }
        }
    }

    // MARK: – Local file button

    private var localFileButton: some View {
        Button {
            showFilePicker = true
        } label: {
            Label("Open Local File", systemImage: "folder.badge.plus")
                .font(.headline)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
        }
        .buttonStyle(.borderedProminent)
        .tint(Color(red: 0.96, green: 0.65, blue: 0.14))
    }

    // MARK: – Error

    private func errorBanner(_ msg: String) -> some View {
        Text(msg)
            .font(.caption)
            .foregroundColor(.red)
            .padding(8)
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 8))
    }

    // MARK: – Actions

    private func loadCatalog() async {
        isLoadingCatalog = true
        defer { isLoadingCatalog = false }
        do {
            catalog = try await streamLoader.fetchCatalog()
        } catch {
            // Non-fatal – the user can still open local files.
            errorMessage = "CDN catalog unavailable: \(error.localizedDescription)"
        }
    }

    private func playStream(_ entry: CDNStreamLoader.StreamEntry) async {
        do {
            let url = try await streamLoader.resolvePlaybackURL(for: entry)
            await startPlayback(.stream(url: url))
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func startPlayback(_ source: MediaSource) async {
        // Close existing immersive space if open.
        if appModel.isImmersiveSpaceOpen {
            await dismissImmersiveSpace()
            appModel.isImmersiveSpaceOpen = false
        }

        appModel.activeSource = source

        let result = await openImmersiveSpace(id: AppModel.immersiveSpaceID)
        switch result {
        case .opened:
            appModel.isImmersiveSpaceOpen = true
            // Dismiss launcher once immersive playback starts.
            dismissWindow(id: AppModel.launcherWindowID)
        case .error:
            errorMessage = "Failed to open immersive space."
        case .userCancelled:
            break
        @unknown default:
            break
        }
    }
}

// MARK: – Stream tile

/// A single stream card in the horizontal scroll.
struct StreamTileView: View {

    let entry: CDNStreamLoader.StreamEntry
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            VStack(alignment: .leading, spacing: 8) {
                // Thumbnail placeholder.
                RoundedRectangle(cornerRadius: 12)
                    .fill(
                        LinearGradient(
                            colors: [
                                Color(red: 0.15, green: 0.08, blue: 0.25),
                                Color(red: 0.08, green: 0.08, blue: 0.12)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 200, height: 120)
                    .overlay {
                        Image(systemName: "play.circle.fill")
                            .font(.system(size: 36))
                            .foregroundStyle(.white.opacity(0.8))
                    }

                Text(entry.title)
                    .font(.caption)
                    .foregroundColor(.white)
                    .lineLimit(1)

                if let dur = entry.durationSeconds {
                    Text(formatDuration(dur))
                        .font(.caption2)
                        .foregroundColor(.secondary)
                }
            }
        }
        .buttonStyle(.plain)
    }

    private func formatDuration(_ seconds: Double) -> String {
        let m = Int(seconds) / 60
        let s = Int(seconds) % 60
        return String(format: "%d:%02d", m, s)
    }
}
