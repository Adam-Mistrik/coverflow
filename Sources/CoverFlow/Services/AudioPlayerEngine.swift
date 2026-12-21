@preconcurrency import AVFoundation
import Foundation

/// Subtle warm retro synth preview player for Demo tracks so users can test playback immediately
/// before adding local MP3/M4A/FLAC files or connecting Apple Music.
final class DemoSynthPlayer: @unchecked Sendable {
    private var engine: AVAudioEngine?
    private var sourceNode: AVAudioSourceNode?
    private var isPlaying = false
    private var phase: Double = 0
    private var volume: Float = 0.75
    private var seed: Int = 0
    private var sampleTime: Double = 0

    func start(seed: Int, volume: Float) {
        stop()
        self.seed = seed
        self.volume = volume
        self.phase = 0
        self.sampleTime = 0

        let engine = AVAudioEngine()
        let format = engine.outputNode.outputFormat(forBus: 0)
        let sampleRate = format.sampleRate > 0 ? format.sampleRate : 44100.0

        // Pleasant major7/minor9 chord progressions keyed by demo seed
        let progressions: [[[Double]]] = [
            [[220.0, 261.63, 329.63, 392.0], [174.61, 220.0, 261.63, 329.63], [196.0, 246.94, 293.66, 392.0], [164.81, 196.0, 246.94, 329.63]],
            [[261.63, 329.63, 392.0, 493.88], [220.0, 261.63, 329.63, 392.0], [174.61, 220.0, 261.63, 349.23], [196.0, 246.94, 293.66, 349.23]],
            [[196.0, 246.94, 293.66, 369.99], [164.81, 196.0, 246.94, 293.66], [146.83, 220.0, 261.63, 329.63], [130.81, 196.0, 246.94, 329.63]]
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

/// Unified audio playback engine supporting local audio files (AVPlayer),
/// demo synth previews (AVAudioEngine), and Apple Music (AppleMusicBridge).
@MainActor
public final class AudioPlayerEngine {
    private var avPlayer: AVPlayer?
    private var timeObserver: Any?
    private var endObserver: NSObjectProtocol?
    private let demoSynth = DemoSynthPlayer()
    private var demoTimer: Timer?
    private var appleMusicPollTimer: Timer?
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
            if case .appleMusic = currentTrack?.source {
                let vol = volume
                Task { await appleMusicBridge.setVolume(vol) }
            }
        }
    }

    public var onStateChanged: (() -> Void)?
    public var onTrackFinished: (() -> Void)?
    public var onAppleMusicSync: ((AppleMusicNowPlaying) -> Void)?

    public init(appleMusicBridge: AppleMusicBridge) {
        self.appleMusicBridge = appleMusicBridge
        startAppleMusicPolling()
    }

    public func play(track: Track, in album: Album) {
        stopLocalAndDemo()
        currentTrack = track
        currentAlbum = album
        currentTime = 0
        duration = max(track.duration, 1)

        switch track.source {
        case .localFile(let url):
            Task { await appleMusicBridge.pause() }
            let item = AVPlayerItem(url: url)
            let player = AVPlayer(playerItem: item)
            player.volume = Float(volume)
            avPlayer = player

            let interval = CMTime(seconds: 0.25, preferredTimescale: 600)
            timeObserver = player.addPeriodicTimeObserver(forInterval: interval, queue: .main) { [weak self] time in
                MainActor.assumeIsolated {
                    guard let self else { return }
                    self.currentTime = time.seconds
                    if let itemDur = self.avPlayer?.currentItem?.duration.seconds, itemDur.isFinite, itemDur > 0 {
                        self.duration = itemDur
                    }
                    self.onStateChanged?()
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
            onStateChanged?()

        case .demo(let seed):
            Task { await appleMusicBridge.pause() }
            demoSynth.start(seed: seed, volume: Float(volume))
            isPlaying = true
            demoTimer = Timer.scheduledTimer(withTimeInterval: 0.25, repeats: true) { [weak self] _ in
                MainActor.assumeIsolated {
                    guard let self, self.isPlaying else { return }
                    self.currentTime += 0.25
                    if self.currentTime >= self.duration {
                        self.onTrackFinished?()
                    } else {
                        self.onStateChanged?()
                    }
                }
            }
            onStateChanged?()

        case .appleMusic(let pid):
            isPlaying = true
            onStateChanged?()
            Task {
                do {
                    try await appleMusicBridge.playTrack(persistentID: pid)
                } catch {
                    await MainActor.run {
                        self.isPlaying = false
                        self.onStateChanged?()
                    }
                }
            }
        }
    }

    public func togglePlayPause() {
        guard let track = currentTrack else { return }
        switch track.source {
        case .localFile:
            if isPlaying {
                avPlayer?.pause()
                isPlaying = false
            } else {
                avPlayer?.play()
                isPlaying = true
            }
            onStateChanged?()

        case .demo:
            isPlaying.toggle()
            demoSynth.setPaused(!isPlaying)
            onStateChanged?()

        case .appleMusic:
            isPlaying.toggle()
            onStateChanged?()
            Task { await appleMusicBridge.togglePlayPause() }
        }
    }

    public func seek(to seconds: TimeInterval) {
        let clamped = max(0, min(duration, seconds))
        currentTime = clamped
        guard let track = currentTrack else { return }

        switch track.source {
        case .localFile:
            let cmTime = CMTime(seconds: clamped, preferredTimescale: 600)
            avPlayer?.seek(to: cmTime)
        case .demo:
            break
        case .appleMusic:
            Task { await appleMusicBridge.seek(to: clamped) }
        }
        onStateChanged?()
    }

    public func stop() {
        stopLocalAndDemo()
        isPlaying = false
        currentTime = 0
        onStateChanged?()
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
        demoTimer?.invalidate()
        demoTimer = nil
        demoSynth.stop()
    }

    private func startAppleMusicPolling() {
        appleMusicPollTimer = Timer.scheduledTimer(withTimeInterval: 1.5, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self else { return }
                guard case .appleMusic = self.currentTrack?.source else { return }
                if let info = await self.appleMusicBridge.pollNowPlaying() {
                    self.isPlaying = info.isPlaying
                    self.currentTime = info.position
                    if info.duration > 0 {
                        self.duration = info.duration
                    }
                    self.onAppleMusicSync?(info)
                    self.onStateChanged?()
                }
            }
        }
    }
}
