// AppModel.swift
// Central observable state shared across all scenes.

import SwiftUI
import Observation
import AVFoundation
import Combine

/// Defines which media source the player should consume.
enum MediaSource: Equatable, Sendable {
    /// HLS stream from Cloudflare CDN (MV-HEVC + DD+JOC / ASAF).
    case stream(url: URL)
    /// Local file on-device (selected via document picker).
    case local(url: URL)
}

/// Playback state visible to all views.
@Observable
@MainActor
final class AppModel {

    // MARK: – Scene identifiers

    static let launcherWindowID   = "launcher"
    static let immersiveSpaceID   = "immersivePlayer"

    // MARK: – Playback state

    /// The media source currently loaded (nil = nothing selected).
    var activeSource: MediaSource?

    /// True while the immersive space is presented.
    var isImmersiveSpaceOpen = false

    /// True while media is actively playing.
    var isPlaying = false

    /// Transport position 0…1.
    var playbackProgress: Double = 0

    /// Human-readable elapsed / duration string.
    var timeLabel: String = "00:00 / 00:00"

    // MARK: – CDN configuration

    /// Base URL for the Cloudflare CDN bucket that hosts HLS manifests.
    /// Configured in `CDNConfig.plist` or overridden at runtime.
    var cdnBaseURL: URL = CDNConfig.shared.baseURL

    // MARK: – Error surface

    var lastError: String?
}
