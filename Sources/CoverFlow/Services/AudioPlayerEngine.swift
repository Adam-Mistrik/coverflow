import AppKit
@preconcurrency import AVFoundation
import Foundation
import MediaPlayer

/// Subtle warm retro synth preview player for Demo tracks so users can test playback immediately.
final class DemoSynthPlayer: @unchecked Sendable {
    private var engine: AVAudioEngine?
    private var sourceNode: AVAudioSourceNode?
    private var isPlaying = false
    private var volume: Float = 0.75

    func start(seed: Int, volume: Float) {
        stop()
        self.volume = volume

        let engine = AVAudioEngine()
        let format = engine.outputNode.outputFormat(forBus: 0)
        let sampleRate = format.sampleRate > 0 ? format.sampleRate : 44100.0

        let progressions: [[[Double]]] = [
            [[220.0, 261.63, 329.63, 392.0], [174.61, 220.0, 261.63, 329.63], [196.0, 246.94, 293.66, 392.0], [164.81, 196.0, 246.94, 329.63]],
            [[261.63, 329.63, 392.0, 493.88], [220.0, 261.63, 329.63, 392.0], [174.61, 220.0, 261.63, 349.23], [196.0, 246.94, 293.66, 349.23]],
            [[196.0, 246.94, 293.66, 369.99], [164.81, 196.0, 246.94, 329.63], [146.83, 220.0, 261.63, 329.63], [130.81, 196.0, 246.94, 329.63]]
        ]
        let chords = progressions[abs(seed) % progressions.count]
        let transpose = pow(2.0, Double((seed % 5) - 2) / 12.0)

        var localTime: Double = 0
        let node = AVAudioSourceNode { [weak self] _, _, frameCount, audioBufferList -> OSStatus in
            guard let self else { return noErr }
            let ablPointer = UnsafeMutableAudioBufferListPointer(audioBufferList)
            let gain = self.isPlaying ? self.volume * 0.14 : 0.0

            for frame in 0..<Int(frameCount) {
                let chordDuration = 2.4
                let chordIndex = Int(localTime / chordDuration) % chords.count
                let posInChord = localTime.truncatingRemainder(dividingBy: chordDuration)
                let env = sin(min(1.0, posInChord / 0.12) * .pi * 0.5) * exp(-posInChord * 0.65)

                let chord = chords[chordIndex]
                var sample: Double = 0
                for (idx, freq) in chord.enumerated() {
                    let f = freq * transpose
                    let detune = 1.0 + Double(idx) * 0.0012
                    sample += sin(2.0 * .pi * f * detune * localTime) * 0.30
                    sample += sin(4.0 * .pi * f * localTime) * 0.06
                }
                let val = Float(sample * env) * gain
                localTime += 1.0 / sampleRate

                for buffer in ablPointer {
                    if let data = buffer.mData?.assumingMemoryBound(to: Float.self) {
                        data[frame] = val
                    }
                }
            }
            return noErr
        }

        engine.attach(node)
        engine.connect(node, to: engine.mainMixerNode, format: format)
        do {
            try engine.start()
            self.engine = engine
            self.sourceNode = node
            self.isPlaying = true
        } catch {
            self.isPlaying = false
        }
    }

    func setPaused(_ paused: Bool) {
        isPlaying = !paused
    }

    func setVolume(_ vol: Float) {
        volume = vol
    }

    func stop() {
        isPlaying = false
        engine?.stop()
        engine = nil
        sourceNode = nil
    }
}

/// Unified audio playback engine supporting:
/// - Local audio files (`AVPlayer` with frame-accurate seeking)
/// - Demo synth previews (`AVAudioEngine`)
/// - Apple Music (`AppleMusicBridge` + smooth 0.2s progress interpolation + `DistributedNotificationCenter` + poll debounce so pausing NEVER stutters)
/// - Mac hardware media keys & Control Center Now Playing (`MPRemoteCommandCenter` + `MPNowPlayingInfoCenter`)
@MainActor
public final class AudioPlayerEngine {
    private var avPlayer: AVPlayer?
    private var timeObserver: Any?
    private var endObserver: NSObjectProtocol?
    private var musicDistObserver: NSObjectProtocol?
    private let demoSynth = DemoSynthPlayer()
    private var progressTickTimer: Timer?
    private var appleMusicPollTimer: Timer?
    private var playingAppleMusicViaLocalFile = false
    private var ignoreExternalSyncUntil: Date = .distantPast
    public let appleMusicBridge: AppleMusicBridge

    public private(set) var currentTrack: Track?
    public private(set) var currentAlbum: Album?
    public private(set) var isPlaying: Bool = false
    public private(set) var currentTime: TimeInterval = 0
    public private(set) var duration: TimeInterval = 0
    public var volume: Double = 0.8 {
        didSet {
            avPlayer?.volume = Float(volume)
            demoSynth.setVolume(Float(volume))
            if case .appleMusic = currentTrack?.source, !playingAppleMusicViaLocalFile {
                let vol = volume
                Task { await appleMusicBridge.setVolume(vol) }
            }
        }
    }

    public var onStateChanged: (() -> Void)?
    public var onTimeTick: ((TimeInterval, TimeInterval) -> Void)?
    public var onTrackFinished: (() -> Void)?
    public var onAppleMusicSync: ((AppleMusicNowPlaying) -> Void)?
    public var onPlaybackError: ((String) -> Void)?
    public var onRemoteNext: (() -> Void)?
    public var onRemotePrevious: (() -> Void)?
    public var onRemoteTogglePlayPause: (() -> Void)?

    public init(appleMusicBridge: AppleMusicBridge) {
        self.appleMusicBridge = appleMusicBridge
        setupRemoteCommandCenter()
        installAppleMusicNotificationObserver()
        startTimers()
    }

    public func adoptExternalAppleMusicTrack(_ track: Track, album: Album?, position: TimeInterval, duration: TimeInterval, isPlaying: Bool) {
        currentTrack = track
        if let album { currentAlbum = album }
        if duration > 0 { self.duration = duration }
        self.currentTime = max(0, min(self.duration > 0 ? self.duration : position, position))
        self.isPlaying = isPlaying
        onTimeTick?(self.currentTime, self.duration)
    }

    public func play(track: Track, in album: Album) {
        stopLocalAndDemo()
        playingAppleMusicViaLocalFile = false
        ignoreExternalSyncUntil = Date().addingTimeInterval(1.4)
        currentTrack = track
        currentAlbum = album
        currentTime = 0
        duration = max(track.duration, 1)

        switch track.source {
        case .localFile(let url):
            Task { await appleMusicBridge.pause() }
            startAVPlayer(url: url)

        case .demo(let seed):
            Task { await appleMusicBridge.pause() }
            demoSynth.start(seed: seed, volume: Float(volume))
            isPlaying = true
            updateSystemNowPlayingInfo()
            onStateChanged?()
            onTimeTick?(currentTime, duration)

        case .appleMusic(let pid, let fallbackURL):
            isPlaying = true
            onStateChanged?()
            onTimeTick?(currentTime, duration)
            Task {
                do {
                    try await appleMusicBridge.playTrack(persistentID: pid, title: track.title, album: track.albumTitle)
                } catch {
                    await MainActor.run {
                        if let fallbackURL, FileManager.default.fileExists(atPath: fallbackURL.path) {
                            self.playingAppleMusicViaLocalFile = true
                            self.startAVPlayer(url: fallbackURL)
                        } else {
                            self.isPlaying = false
                            self.onPlaybackError?(error.localizedDescription)
                            self.onStateChanged?()
                        }
                    }
                }
            }
        }
    }

    private func startAVPlayer(url: URL) {
        let item = AVPlayerItem(url: url)
        let player = AVPlayer(playerItem: item)
        player.volume = Float(volume)
        avPlayer = player

        let interval = CMTime(seconds: 0.2, preferredTimescale: 600)
        timeObserver = player.addPeriodicTimeObserver(forInterval: interval, queue: .main) { [weak self] time in
            MainActor.assumeIsolated {
                guard let self else { return }
                let secs = time.seconds
                if secs.isFinite && secs >= 0 {
                    self.currentTime = secs
                }
                if let itemDur = self.avPlayer?.currentItem?.duration.seconds, itemDur.isFinite, itemDur > 0 {
                    self.duration = itemDur
                }
                self.onTimeTick?(self.currentTime, self.duration)
            }
        }

        endObserver = NotificationCenter.default.addObserver(
            forName: .AVPlayerItemDidPlayToEndTime,
            object: item,
            queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.onTrackFinished?()
            }
        }

        player.play()
        isPlaying = true
        updateSystemNowPlayingInfo()
        onStateChanged?()
        onTimeTick?(currentTime, duration)
    }

    public func togglePlayPause() {
        guard let track = currentTrack else { return }
        ignoreExternalSyncUntil = Date().addingTimeInterval(1.2)

        switch track.source {
        case .localFile:
            toggleAVPlayer()

        case .demo:
            isPlaying.toggle()
            demoSynth.setPaused(!isPlaying)
            updateSystemNowPlayingInfo()
            onStateChanged?()

        case .appleMusic:
            if playingAppleMusicViaLocalFile {
                toggleAVPlayer()
            } else {
                isPlaying.toggle()
                onStateChanged?()
                Task { await appleMusicBridge.togglePlayPause() }
            }
        }
    }

    private func toggleAVPlayer() {
        if isPlaying {
            avPlayer?.pause()
            isPlaying = false
        } else {
            avPlayer?.play()
            isPlaying = true
        }
        updateSystemNowPlayingInfo()
        onStateChanged?()
    }

    public func seek(to seconds: TimeInterval) {
        let clamped = max(0, min(max(duration, 1), seconds))
        currentTime = clamped
        ignoreExternalSyncUntil = Date().addingTimeInterval(1.2)
        onTimeTick?(currentTime, duration)

        guard let track = currentTrack else { return }
        switch track.source {
        case .localFile:
            avPlayer?.seek(
                to: CMTime(seconds: clamped, preferredTimescale: 600),
                toleranceBefore: .zero,
                toleranceAfter: .zero
            )
            updateSystemNowPlayingInfo()

        case .demo:
            updateSystemNowPlayingInfo()

        case .appleMusic:
            if playingAppleMusicViaLocalFile {
                avPlayer?.seek(
                    to: CMTime(seconds: clamped, preferredTimescale: 600),
                    toleranceBefore: .zero,
                    toleranceAfter: .zero
                )
                updateSystemNowPlayingInfo()
            } else {
                Task { await appleMusicBridge.seek(to: clamped) }
            }
        }
    }

    public func stop() {
        stopLocalAndDemo()
        isPlaying = false
        currentTime = 0
        MPNowPlayingInfoCenter.default().playbackState = .stopped
        onStateChanged?()
        onTimeTick?(0, duration)
    }

    private func stopLocalAndDemo() {
        if let observer = timeObserver {
            avPlayer?.removeTimeObserver(observer)
            timeObserver = nil
        }
        if let endObserver {
            NotificationCenter.default.removeObserver(endObserver)
            self.endObserver = nil
        }
        avPlayer?.pause()
        avPlayer = nil
        demoSynth.stop()
    }

    // MARK: - Mac Hardware Media Keys & Control Center Now Playing

    private func setupRemoteCommandCenter() {
        let center = MPRemoteCommandCenter.shared()

        center.playCommand.isEnabled = true
        center.playCommand.addTarget { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self else { return }
                if !self.isPlaying {
                    self.onRemoteTogglePlayPause?()
                }
            }
            return .success
        }

        center.pauseCommand.isEnabled = true
        center.pauseCommand.addTarget { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self else { return }
                if self.isPlaying {
                    self.onRemoteTogglePlayPause?()
                }
            }
            return .success
        }

        center.togglePlayPauseCommand.isEnabled = true
        center.togglePlayPauseCommand.addTarget { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.onRemoteTogglePlayPause?()
            }
            return .success
        }

        center.nextTrackCommand.isEnabled = true
        center.nextTrackCommand.addTarget { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.onRemoteNext?()
            }
            return .success
        }

        center.previousTrackCommand.isEnabled = true
        center.previousTrackCommand.addTarget { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.onRemotePrevious?()
            }
            return .success
        }

        center.changePlaybackPositionCommand.isEnabled = true
        center.changePlaybackPositionCommand.addTarget { [weak self] event in
            guard let posEvent = event as? MPChangePlaybackPositionCommandEvent else {
                return .commandFailed
            }
            let targetTime = posEvent.positionTime
            Task { @MainActor [weak self] in
                self?.seek(to: targetTime)
            }
            return .success
        }
    }

    private func updateSystemNowPlayingInfo() {
        guard let track = currentTrack else { return }
        if case .appleMusic = track.source, !playingAppleMusicViaLocalFile {
            // Music.app owns system Now Playing when playing directly in Apple Music
            return
        }

        var info: [String: Any] = [
            MPMediaItemPropertyTitle: track.title,
            MPMediaItemPropertyArtist: track.artist,
            MPMediaItemPropertyAlbumTitle: track.albumTitle,
            MPMediaItemPropertyPlaybackDuration: duration,
            MPNowPlayingInfoPropertyElapsedPlaybackTime: currentTime,
            MPNowPlayingInfoPropertyPlaybackRate: isPlaying ? 1.0 : 0.0
        ]

        if let artData = currentAlbum?.artworkData, let nsImage = NSImage(data: artData) {
            let artwork = MPMediaItemArtwork(boundsSize: nsImage.size) { _ in nsImage }
            info[MPMediaItemPropertyArtwork] = artwork
        }

        let center = MPNowPlayingInfoCenter.default()
        center.nowPlayingInfo = info
        center.playbackState = isPlaying ? .playing : .paused
    }

    // MARK: - Smooth Progress Ticking & Apple Music Live Sync

    private func installAppleMusicNotificationObserver() {
        musicDistObserver = DistributedNotificationCenter.default().addObserver(
            forName: Notification.Name("com.apple.Music.playerInfo"),
            object: nil,
            queue: .main
        ) { [weak self] notification in
            let userInfo = notification.userInfo
            let state = (userInfo?["Player State"] as? String) ?? ""
            let title = userInfo?["Name"] as? String
            let artist = userInfo?["Artist"] as? String
            let album = userInfo?["Album"] as? String
            let totalMs = (userInfo?["Total Time"] as? NSNumber)?.doubleValue ?? 0
            let pidNum = userInfo?["PersistentID"] as? NSNumber
            let pidHex = pidNum.map { String(format: "%016llX", $0.uint64Value) }

            MainActor.assumeIsolated {
                guard let self else { return }
                if self.isLocallyPlayingInApp { return }

                let playing = (state == "Playing")
                let stopped = (state == "Stopped")
                let info = AppleMusicNowPlaying(
                    isPlaying: playing,
                    isStopped: stopped,
                    persistentID: pidHex,
                    title: title,
                    artist: artist,
                    album: album,
                    position: playing ? 0 : self.currentTime,
                    duration: totalMs / 1000.0,
                    volume: self.volume
                )
                if Date() >= self.ignoreExternalSyncUntil {
                    self.isPlaying = playing
                }
                if info.duration > 0 { self.duration = info.duration }
                self.onAppleMusicSync?(info)
                self.onStateChanged?()
                self.onTimeTick?(self.currentTime, self.duration)
            }
        }
    }

    private var isLocallyPlayingInApp: Bool {
        guard isPlaying, let src = currentTrack?.source else { return false }
        switch src {
        case .localFile, .demo: return true
        case .appleMusic: return playingAppleMusicViaLocalFile
        }
    }

    private func startTimers() {
        // 0.2s smooth interpolation timer on .common RunLoop mode (keeps ticking even while dragging!)
        let tick = Timer(timeInterval: 0.2, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self, self.isPlaying, let track = self.currentTrack else { return }
                switch track.source {
                case .demo:
                    self.currentTime += 0.2
                    if self.currentTime >= self.duration {
                        self.onTrackFinished?()
                    } else {
                        self.onTimeTick?(self.currentTime, self.duration)
                    }
                case .appleMusic where !self.playingAppleMusicViaLocalFile:
                    if self.duration > 0 {
                        self.currentTime = min(self.duration, self.currentTime + 0.2)
                        self.onTimeTick?(self.currentTime, self.duration)
                    }
                case .localFile, .appleMusic:
                    break
                }
            }
        }
        RunLoop.main.add(tick, forMode: .common)
        progressTickTimer = tick

        // 1.0s authoritative Apple Music sync (picks up tracks started in Music.app too!)
        let poll = Timer(timeInterval: 1.0, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self else { return }
                guard !self.isLocallyPlayingInApp else { return }
                guard Date() >= self.ignoreExternalSyncUntil else { return }

                if let info = await self.appleMusicBridge.pollNowPlaying() {
                    guard Date() >= self.ignoreExternalSyncUntil else { return }
                    if info.isStopped {
                        if case .appleMusic = self.currentTrack?.source, !self.playingAppleMusicViaLocalFile {
                            if self.isPlaying {
                                self.isPlaying = false
                                self.onStateChanged?()
                            }
                        }
                        return
                    }
                    let stateChanged = (self.isPlaying != info.isPlaying)
                    self.isPlaying = info.isPlaying
                    if info.duration > 0 {
                        self.duration = info.duration
                    }
                    // Smoothly reconcile position (avoid micro-jitter if within 0.6s while playing)
                    if !info.isPlaying || abs(self.currentTime - info.position) > 0.65 || self.currentTime == 0 {
                        self.currentTime = info.position
                    }
                    self.onAppleMusicSync?(info)
                    if stateChanged {
                        self.onStateChanged?()
                    }
                    self.onTimeTick?(self.currentTime, self.duration)
                }
            }
        }
        RunLoop.main.add(poll, forMode: .common)
        appleMusicPollTimer = poll
    }
}
