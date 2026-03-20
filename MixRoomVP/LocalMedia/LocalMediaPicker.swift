// LocalMediaPicker.swift
// File-system picker for loading local MV-HEVC / spatial video from on-device storage.

import SwiftUI
import UniformTypeIdentifiers

/// Presents the system file-importer sheet constrained to video content types.
///
/// Supports sideloaded MV-HEVC files (.mov, .mp4) transferred via:
///   - AirDrop
///   - Files app / iCloud Drive
///   - USB-C direct transfer
///   - Developer sideload
struct LocalMediaPicker: View {

    @Binding var isPresented: Bool
    let onPicked: (URL) -> Void

    /// Content types accepted for local playback.
    private static let videoTypes: [UTType] = [
        .movie,
        .mpeg4Movie,
        .quickTimeMovie,
        // MV-HEVC files are QuickTime containers; the above covers them.
    ]

    var body: some View {
        // Invisible anchor – the `.fileImporter` modifier drives the UI.
        Color.clear
            .frame(width: 0, height: 0)
            .fileImporter(
                isPresented: $isPresented,
                allowedContentTypes: Self.videoTypes,
                allowsMultipleSelection: false
            ) { result in
                switch result {
                case .success(let urls):
                    guard let url = urls.first else { return }

                    // Gain security-scoped access for sandboxed reading.
                    let accessed = url.startAccessingSecurityScopedResource()
                    defer {
                        if accessed { url.stopAccessingSecurityScopedResource() }
                    }

                    // Copy to app sandbox so playback continues after picker dismisses.
                    let destination = LocalMediaPicker.sandboxCopy(of: url)
                    onPicked(destination ?? url)

                case .failure(let error):
                    print("[LocalMediaPicker] file import error: \(error)")
                }
            }
    }

    // MARK: – Sandbox copy

    /// Copies the selected file into the app's tmp directory so AVPlayer
    /// can access it after the security-scoped bookmark expires.
    private static func sandboxCopy(of source: URL) -> URL? {
        let tmp = FileManager.default.temporaryDirectory
            .appendingPathComponent("MixRoomImport", isDirectory: true)

        try? FileManager.default.createDirectory(at: tmp, withIntermediateDirectories: true)

        let dest = tmp.appendingPathComponent(source.lastPathComponent)

        // Remove any previous copy.
        try? FileManager.default.removeItem(at: dest)

        do {
            try FileManager.default.copyItem(at: source, to: dest)
            return dest
        } catch {
            print("[LocalMediaPicker] sandbox copy failed: \(error)")
            return nil
        }
    }
}
