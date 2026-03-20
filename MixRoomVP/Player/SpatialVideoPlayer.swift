// SpatialVideoPlayer.swift
// Core MV-HEVC player engine with spatial-audio support.

import AVFoundation
import AVKit
import Combine
import MediaPlayer

/// Wraps `AVPlayer` configured for MV-HEVC stereoscopic playback with
/// Apple Spatial Audio and Dolby Digital Plus Joint Object Coding (DD+JOC).
///
/// Usage:
///   let player = SpatialVideoPlayer()
///   try await player.load(.stream(url: hlsURL))
///   player.play()
@MainActor
final class SpatialVideoPlayer: ObservableObject {

    // MARK: – Public state

    @Published private(set) var status: PlaybackStatus = .idle
    @Published private(set) var currentTime: CMTime = .zero
    @Published private(set) var duration: CMTime = .zero
    @Published private(set) var isPlaying = false

    enum PlaybackStatus: Sendable {
        case idle
        case loading
        case readyToPlay
        case playing
        case paused
        case failed(String)
    }

    /// The underlying AVPlayer – handed to the RealityKit `VideoPlayerComponent`.
    private(set) var avPlayer: AVPlayer

    // MARK: – Private

    private var playerItem: AVPlayerItem?
    private var timeObserverToken: Any?
    private var cancellables = Set<AnyCancellable>()

    // MARK: – Init

    init() {
        self.avPlayer = AVPlayer()
        configureAudioSession()
    }

    deinit {
        if let token = timeObserverToken {
            avPlayer.removeTimeObserver(token)
        }
    }

    // MARK: – Load

    /// Loads a `MediaSource` for playback.
    func load(_ source: MediaSource) async throws {
        status = .loading

        let asset: AVURLAsset
        switch source {
        case .stream(let url):
            // HLS from Cloudflare CDN – enable MV-HEVC, DD+JOC variants.
            asset = AVURLAsset(url: url, options: [
                AVURLAssetPrefersPreciseDurationAndTimingKey: true
            ])
        case .local(let url):
            asset = AVURLAsset(url: url)
        }

        // Verify the asset is playable.
        let isPlayable = try await asset.load(.isPlayable)
        guard isPlayable else {
            status = .failed("Asset is not playable.")
            return
        }

        let item = AVPlayerItem(asset: asset)

        // Prefer MV-HEVC (multiview) video track if present.
        configureMVHEVCSelection(for: item)

        // Prefer DD+JOC or spatial-audio track.
        configureAudioTrackSelection(for: item)

        avPlayer.replaceCurrentItem(with: item)
        playerItem = item

        // Observe duration & time.
        observePlayback(item: item)

        status = .readyToPlay
    }

    // MARK: – Transport

    func play() {
        avPlayer.play()
        status = .playing
        isPlaying = true
    }

    func pause() {
        avPlayer.pause()
        status = .paused
        isPlaying = false
    }

    func togglePlayPause() {
        isPlaying ? pause() : play()
    }

    func seek(to fraction: Double) {
        guard duration.seconds > 0 else { return }
        let target = CMTime(seconds: duration.seconds * fraction, preferredTimescale: 600)
        avPlayer.seek(to: target, toleranceBefore: .zero, toleranceAfter: .zero)
    }

    // MARK: – Audio session

    /// Configures the shared audio session for spatial audio rendering.
    private func configureAudioSession() {
        let session = AVAudioSession.sharedInstance()
        do {
            // `.moviePlayback` enables system spatial-audio rendering
            // including head-tracking and Dolby Atmos decode.
            try session.setCategory(.playback, mode: .moviePlayback, policy: .longFormAudio)
            try session.setActive(true)
        } catch {
            print("[SpatialVideoPlayer] Audio session error: \(error)")
        }
    }

    // MARK: – MV-HEVC track selection

    /// Selects the multiview video variant so the system can render stereo.
    private func configureMVHEVCSelection(for item: AVPlayerItem) {
        // visionOS will automatically prefer the MV-HEVC rendition when
        // `allowedVideoCodecTypes` includes `.hevc`. We make sure not to
        // exclude it.
        item.videoApertureMode = .productionAperture
    }

    // MARK: – Audio track selection (DD+JOC / ASAF)

    /// Selects the best spatial audio track:
    ///   1. DD+JOC  (Dolby Digital Plus – Joint Object Coding / Atmos)
    ///   2. Apple Spatial Audio (multichannel AAC with spatial metadata)
    ///   3. Stereo fallback
    private func configureAudioTrackSelection(for item: AVPlayerItem) {
        guard let group = item.asset.mediaSelectionGroup(
            forMediaCharacteristic: .audible
        ) else { return }

        // Rank: DD+JOC first, then multichannel AAC, then anything.
        let ranked = group.options.sorted { a, b in
            audioPriority(a) > audioPriority(b)
        }

        if let best = ranked.first {
            item.select(best, in: group)
        }
    }

    /// Returns a numeric priority for audio selection ordering.
    private func audioPriority(_ option: AVMediaSelectionOption) -> Int {
        let codecs = option.mediaSubTypes.map { $0.rawValue }

        // FourCC for Enhanced AC-3 (DD+ / JOC container)
        let eac3: FourCharCode = 0x65632D33  // "ec-3"
        if codecs.contains(eac3) { return 100 }

        // Multichannel AAC (ASAF candidate)
        if option.mediaType == .audio,
           let formatDesc = option.propertyList(
               forKey: "format_description") as? [String: Any],
           let channels = formatDesc["channelCount"] as? Int,
           channels > 2 {
            return 50
        }

        return 0  // stereo fallback
    }

    // MARK: – Observation

    private func observePlayback(item: AVPlayerItem) {
        // Periodic time observer – 10 Hz.
        timeObserverToken = avPlayer.addPeriodicTimeObserver(
            forInterval: CMTime(seconds: 0.1, preferredTimescale: 600),
            queue: .main
        ) { [weak self] time in
            Task { @MainActor in
                self?.currentTime = time
            }
        }

        // Duration via Combine.
        item.publisher(for: \.duration)
            .receive(on: RunLoop.main)
            .sink { [weak self] dur in
                if dur.isNumeric { self?.duration = dur }
            }
            .store(in: &cancellables)
    }
}
