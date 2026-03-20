// MixRoomVPApp.swift
// MixRoomVP – Vision Pro native MV-HEVC immersive player
//
// Targets: visionOS 2.0+ | Apple Vision Pro (N301) & Apple Vision Pro 2 (N107)

import SwiftUI
import RealityKit

/// Top-level app entry point.
///
/// Scene graph:
///   1. WindowGroup        – lightweight 2D launcher / media-browser
///   2. ImmersiveSpace     – full 180° hemispheric playback environment
///
/// The immersive space is opened on-demand once the user selects a stream
/// or local asset from the launcher window.
@main
struct MixRoomVPApp: App {

    @State private var appModel = AppModel()

    var body: some Scene {

        // MARK: – Launcher window (2D glass pane)
        WindowGroup(id: AppModel.launcherWindowID) {
            LauncherView()
                .environment(appModel)
        }
        .defaultSize(width: 720, height: 480)
        .windowResizability(.contentSize)

        // MARK: – 180° immersive playback space
        ImmersiveSpace(id: AppModel.immersiveSpaceID) {
            ImmersivePlayerView()
                .environment(appModel)
        }
        .immersionStyle(selection: .constant(.full), in: .full)
        // `.full` → no passthrough, complete hemispheric dome.
    }
}
