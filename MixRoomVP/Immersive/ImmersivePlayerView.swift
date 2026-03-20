// ImmersivePlayerView.swift
// Full 180° hemispheric immersive playback environment.

import SwiftUI
import RealityKit
import AVFoundation

/// Renders a half-dome (hemisphere) mesh that maps the MV-HEVC video
/// onto the user's forward-facing 180° field of view.
///
/// Architecture:
///   ┌──────────────────────────────────┐
///   │  ImmersiveSpace (.full)          │
///   │  ├─ EnvironmentEntity (skybox)   │  ← MixRoom vibe graphics
///   │  ├─ HemisphereVideoEntity        │  ← 180° MV-HEVC projection
///   │  └─ TransportControlAttachment   │  ← gaze-activated HUD
///   └──────────────────────────────────┘
struct ImmersivePlayerView: View {

    @Environment(AppModel.self) private var appModel
    @StateObject private var player = SpatialVideoPlayer()
    @StateObject private var audioManager = SpatialAudioManager()
    @State private var hemisphereEntity: Entity?

    var body: some View {
        RealityView { content, attachments in

            // 1. Environment skybox (MixRoom branded vibe).
            let environment = MixRoomEnvironment.build()
            content.add(environment)

            // 2. 180° hemisphere video surface.
            let hemisphere = HemisphereVideoEntity.build(player: player)
            content.add(hemisphere)
            hemisphereEntity = hemisphere

            // 3. Attach SwiftUI transport controls as a billboard.
            if let controlPanel = attachments.entity(for: "transportControls") {
                controlPanel.position = SIMD3<Float>(0, -0.3, -1.2)
                content.add(controlPanel)
            }

        } update: { content, _ in
            // Update hemisphere material when player item changes.
            if let entity = hemisphereEntity {
                HemisphereVideoEntity.updateMaterial(on: entity, player: player)
            }

        } attachments: {
            Attachment(id: "transportControls") {
                TransportControlsView(player: player, audioManager: audioManager)
                    .frame(width: 520, height: 100)
                    .glassBackgroundEffect()
            }
        }
        .task {
            await loadActiveSource()
        }
        .onChange(of: appModel.activeSource) {
            Task { await loadActiveSource() }
        }
    }

    // MARK: – Helpers

    private func loadActiveSource() async {
        guard let source = appModel.activeSource else { return }
        do {
            try await player.load(source)
            audioManager.activateSession()
            if let item = player.avPlayer.currentItem {
                audioManager.detectCodec(from: item)
            }
            player.play()
            appModel.isPlaying = true
        } catch {
            appModel.lastError = error.localizedDescription
        }
    }
}
