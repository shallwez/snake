import AVFoundation

@MainActor
final class AudioManager {
    static let shared = AudioManager()

    enum Effect { case eat, crash, respawn }

    private let engine = AVAudioEngine()
    private let musicPlayer = AVAudioPlayerNode()
    private let effectPlayer = AVAudioPlayerNode()
    private let format = AVAudioFormat(standardFormatWithSampleRate: 22_050, channels: 2)!
    private var musicStarted = false
    private var effects: [Effect: AVAudioPCMBuffer] = [:]

    private init() {
        engine.attach(musicPlayer)
        engine.attach(effectPlayer)
        engine.connect(musicPlayer, to: engine.mainMixerNode, format: format)
        engine.connect(effectPlayer, to: engine.mainMixerNode, format: format)
        musicPlayer.volume = 0.16
        effectPlayer.volume = 0.42
        effects[.eat] = makeEffect(duration: 0.14) { time, progress in
            let frequency = progress < 0.48 ? 880.0 : 1_318.5
            let bell = sin(2 * .pi * frequency * time) + 0.18 * sin(2 * .pi * frequency * 2 * time)
            return bell * exp(-9 * progress) * 0.48
        }
        effects[.crash] = makeEffect(duration: 0.42) { time, progress in
            let frequency = 420 - 235 * progress + sin(progress * .pi * 5) * 16
            let boing = sin(2 * .pi * frequency * time) + 0.12 * sin(2 * .pi * frequency * 0.5 * time)
            return boing * pow(1 - progress, 1.7) * 0.46
        }
        effects[.respawn] = makeEffect(duration: 0.58) { time, progress in
            let notes = [523.25, 659.25, 783.99, 1_046.5]
            let noteIndex = min(3, Int(progress * 4))
            let local = (progress * 4).truncatingRemainder(dividingBy: 1)
            let frequency = notes[noteIndex]
            let sparkle = sin(2 * .pi * frequency * time) + 0.16 * sin(2 * .pi * frequency * 2 * time)
            return sparkle * exp(-3.8 * local) * 0.32
        }
    }

    func startMusic() {
        guard !musicStarted else { return }
        musicStarted = true
        let buffer = makeMusic()
        musicPlayer.scheduleBuffer(buffer, at: nil, options: .loops)
        startEngineIfNeeded()
        musicPlayer.play()
    }

    func play(_ effect: Effect) {
        guard let buffer = effects[effect] else { return }
        startEngineIfNeeded()
        effectPlayer.scheduleBuffer(buffer, at: nil, options: .interrupts)
        effectPlayer.play()
    }

    private func startEngineIfNeeded() {
        guard !engine.isRunning else { return }
        engine.prepare()
        try? engine.start()
    }

    private func makeEffect(duration: Double, wave: (Double, Double) -> Double) -> AVAudioPCMBuffer {
        let frames = AVAudioFrameCount(duration * format.sampleRate)
        let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frames)!
        buffer.frameLength = frames
        for frame in 0..<Int(frames) {
            let time = Double(frame) / format.sampleRate
            let progress = Double(frame) / Double(frames)
            let sample = Float(wave(time, progress))
            buffer.floatChannelData?[0][frame] = sample
            buffer.floatChannelData?[1][frame] = sample
        }
        return buffer
    }

    private func makeMusic() -> AVAudioPCMBuffer {
        let duration = 16.0
        let frames = AVAudioFrameCount(duration * format.sampleRate)
        let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frames)!
        buffer.frameLength = frames
        let chords: [[Double]] = [
            [261.63, 329.63, 392.0], [220.0, 261.63, 329.63],
            [174.61, 220.0, 261.63], [196.0, 246.94, 293.66]
        ]
        let melody = [523.25, 659.25, 783.99, 659.25, 587.33, 523.25, 440.0, 493.88,
                      523.25, 587.33, 659.25, 783.99, 659.25, 587.33, 523.25, 392.0]
        for frame in 0..<Int(frames) {
            let time = Double(frame) / format.sampleRate
            let chord = chords[min(3, Int(time / 4.0))]
            let pad = chord.reduce(0.0) { partial, frequency in
                partial + sin(2 * .pi * frequency * 0.5 * time)
            } / Double(chord.count)
            let stepLength = 0.5
            let step = Int(time / stepLength) % melody.count
            let phase = time.truncatingRemainder(dividingBy: stepLength) / stepLength
            let note = melody[step]
            let musicBox = (sin(2 * .pi * note * time) + 0.14 * sin(2 * .pi * note * 2 * time)) * exp(-5.5 * phase)
            let pulsePhase = time.truncatingRemainder(dividingBy: 0.5) / 0.5
            let softPulse = sin(2 * .pi * chord[0] * 0.25 * time) * exp(-7 * pulsePhase)
            let loopFade = min(1, min(time / 0.18, (duration - time) / 0.18))
            let sample = Float((pad * 0.055 + musicBox * 0.085 + softPulse * 0.04) * loopFade)
            buffer.floatChannelData?[0][frame] = sample
            buffer.floatChannelData?[1][frame] = sample * 0.96
        }
        return buffer
    }
}
