// TransportControlsView.swift
// Gaze-activated HUD overlay for playback transport inside the immersive space.

import SwiftUI

/// Floating glass-effect control bar rendered as a RealityKit attachment
/// in the immersive space.
///
/// Layout:
///   [ ◀︎10s ]  [ ▶︎ / ❚❚ ]  [ 10s▶︎ ]  ─── progress bar ───  [ codec badge ]  [ ✕ ]
struct TransportControlsView: View {

    @ObservedObject var player: SpatialVideoPlayer
    @ObservedObject var audioManager: SpatialAudioManager
    @Environment(AppModel.self) private var appModel
    @Environment(\.dismissImmersiveSpace) private var dismissImmersiveSpace
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        HStack(spacing: 20) {

            // Skip back 10 s.
            controlButton(icon: "gobackward.10") {
                skipRelative(seconds: -10)
            }

            // Play / Pause.
            controlButton(icon: player.isPlaying ? "pause.fill" : "play.fill") {
                player.togglePlayPause()
                appModel.isPlaying = player.isPlaying
            }

            // Skip forward 10 s.
            controlButton(icon: "goforward.10") {
                skipRelative(seconds: 10)
            }

            // Progress bar.
            progressSlider
                .frame(maxWidth: .infinity)

            // Time label.
            Text(timeString)
                .font(.caption.monospacedDigit())
                .foregroundColor(.white.opacity(0.9))

            // Audio codec badge.
            codecBadge

            // Close / back to launcher.
            controlButton(icon: "xmark.circle.fill") {
                Task { await exitImmersive() }
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
    }

    // MARK: – Subviews

    private func controlButton(icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.title2)
                .foregroundColor(.white)
                .frame(width: 36, height: 36)
        }
        .buttonStyle(.plain)
    }

    private var progressSlider: some View {
        GeometryReader { geo in
            let fraction = progressFraction
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(.white.opacity(0.2))
                    .frame(height: 4)

                Capsule()
                    .fill(Color(red: 0.96, green: 0.65, blue: 0.14))
                    .frame(width: geo.size.width * fraction, height: 4)
            }
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onEnded { value in
                        let pct = min(max(value.location.x / geo.size.width, 0), 1)
                        player.seek(to: pct)
                    }
            )
        }
        .frame(height: 20)
    }

    private var codecBadge: some View {
        Text(audioManager.activeCodec.rawValue)
            .font(.system(size: 9, weight: .bold, design: .monospaced))
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(
                Capsule().fill(.white.opacity(0.15))
            )
            .foregroundColor(.white.opacity(0.8))
    }

    // MARK: – Helpers

    private var progressFraction: Double {
        guard player.duration.seconds > 0 else { return 0 }
        return min(player.currentTime.seconds / player.duration.seconds, 1)
    }

    private var timeString: String {
        let cur = formatTime(player.currentTime.seconds)
        let dur = formatTime(player.duration.seconds)
        return "\(cur) / \(dur)"
    }

    private func formatTime(_ seconds: Double) -> String {
        guard seconds.isFinite, seconds >= 0 else { return "00:00" }
        let m = Int(seconds) / 60
        let s = Int(seconds) % 60
        return String(format: "%02d:%02d", m, s)
    }

    private func skipRelative(seconds: Double) {
        guard player.duration.seconds > 0 else { return }
        let target = (player.currentTime.seconds + seconds) / player.duration.seconds
        player.seek(to: min(max(target, 0), 1))
    }

    private func exitImmersive() async {
        player.pause()
        await dismissImmersiveSpace()
        appModel.isImmersiveSpaceOpen = false
        appModel.isPlaying = false
        openWindow(id: AppModel.launcherWindowID)
    }
}
