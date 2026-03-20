// SpatialAudioManager.swift
// Configures Apple Spatial Audio Framework (ASAF) rendering
// and Dolby Digital Plus Joint Object Coding (DD+JOC) passthrough.

import AVFoundation
import AVFAudio

/// Manages the device-level spatial audio pipeline.
///
/// On visionOS the system handles most of the heavy lifting:
///   - Head-tracked binaural rendering for multichannel AAC (ASAF)
///   - Hardware-accelerated Dolby Atmos decode for DD+JOC streams
///
/// This manager ensures the audio session is correctly configured and
/// exposes toggles for the UI (e.g., spatial-audio on/off, head-tracking).
@MainActor
final class SpatialAudioManager: ObservableObject {

    // MARK: – Published state

    @Published var isSpatialAudioEnabled = true
    @Published var isHeadTrackingEnabled = true
    @Published var activeCodec: AudioCodec = .unknown

    enum AudioCodec: String, Sendable {
        case dolbyAtmosJOC = "DD+JOC"
        case appleSpatialAAC = "ASAF"
        case stereo = "Stereo"
        case unknown = "—"
    }

    // MARK: – Init

    init() {
        activateSession()
    }

    // MARK: – Session management

    /// Activates the audio session with the correct category, mode, and
    /// routing policies for spatial playback.
    func activateSession() {
        let session = AVAudioSession.sharedInstance()
        do {
            // `.moviePlayback` + `.longFormAudio` → full Atmos / ASAF decode.
            try session.setCategory(
                .playback,
                mode: .moviePlayback,
                policy: .longFormAudio,
                options: []
            )

            // Enable spatial audio rendering (head-tracked binaural).
            try session.setIntendedSpatialExperience(
                .headTracked(soundStageSize: .automatic)
            )

            try session.setActive(true)
        } catch {
            print("[SpatialAudioManager] session activation failed: \(error)")
        }
    }

    /// Call after `AVPlayerItem.status == .readyToPlay` to detect the
    /// active audio codec.
    func detectCodec(from item: AVPlayerItem) {
        guard let group = item.asset.mediaSelectionGroup(
            forMediaCharacteristic: .audible
        ) else {
            activeCodec = .unknown
            return
        }

        guard let selected = item.currentMediaSelection.selectedMediaOption(in: group) else {
            activeCodec = .unknown
            return
        }

        let subtypes = selected.mediaSubTypes.map { $0.rawValue }
        let eac3: FourCharCode = 0x65632D33

        if subtypes.contains(eac3) {
            activeCodec = .dolbyAtmosJOC
        } else if let format = selected.propertyList(
            forKey: "format_description") as? [String: Any],
            let ch = format["channelCount"] as? Int, ch > 2 {
            activeCodec = .appleSpatialAAC
        } else {
            activeCodec = .stereo
        }
    }

    // MARK: – Toggles

    func toggleSpatialAudio() {
        isSpatialAudioEnabled.toggle()
        let session = AVAudioSession.sharedInstance()
        do {
            if isSpatialAudioEnabled {
                try session.setIntendedSpatialExperience(
                    .headTracked(soundStageSize: .automatic)
                )
            } else {
                try session.setIntendedSpatialExperience(.bypassed)
            }
        } catch {
            print("[SpatialAudioManager] toggle spatial error: \(error)")
        }
    }

    func toggleHeadTracking() {
        isHeadTrackingEnabled.toggle()
        let session = AVAudioSession.sharedInstance()
        do {
            if isHeadTrackingEnabled {
                try session.setIntendedSpatialExperience(
                    .headTracked(soundStageSize: .automatic)
                )
            } else {
                try session.setIntendedSpatialExperience(
                    .fixed(soundStageSize: .automatic)
                )
            }
        } catch {
            print("[SpatialAudioManager] toggle head-tracking error: \(error)")
        }
    }
}
