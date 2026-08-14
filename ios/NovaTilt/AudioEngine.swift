import AVFoundation
import Foundation

/// Every sound in the game is synthesised at runtime — there are no audio
/// assets. A single `AVAudioSourceNode` render callback mixes a small pool of
/// voices plus a step sequencer for the music, so latency is one buffer and the
/// app ships without a byte of sample data.
///
/// The render callback runs on a real-time thread: it must not allocate, lock
/// or touch Swift runtime machinery. Voices live in a preallocated array and
/// are handed over from the main thread through a lock-free-ish command ring.
final class AudioEngine {

    // MARK: Voice model

    enum Wave: Int { case sine, square, saw, triangle, noise }

    private struct Voice {
        var active = false
        var wave: Wave = .sine
        var phase: Double = 0
        var freq: Double = 440
        var freqTarget: Double = 440
        var freqGlide: Double = 0       // per-sample multiplier toward target
        var amp: Double = 0
        var decay: Double = 0.999
        var attack: Double = 0
        var env: Double = 0
        var samplesLeft: Int = 0
        // one-pole low-pass, used for the noise voices
        var lp: Double = 0
        var lpCoeff: Double = 1
    }

    private struct Command {
        var wave: Wave = .sine
        var f0: Double = 440
        var f1: Double = 440
        var duration: Double = 0.1
        var amp: Double = 0.2
        var lpCoeff: Double = 1
        var delay: Double = 0
        var music = false
    }

    private let engine = AVAudioEngine()
    private var source: AVAudioSourceNode!
    private let sampleRate: Double = 44_100
    private let voiceCount = 48

    private var voices: [Voice]
    private var pending: [Command] = []
    private let pendingLock = NSLock()
    private var scheduled: [(fireAt: Double, cmd: Command)] = []

    private var running = false
    var soundOn = true
    var musicOn = true

    // music state
    private var musicPlaying = false
    private var musicGain: Double = 0
    private var musicGainTarget: Double = 0
    private var stepSamples: Int = 0
    private var sampleClock: Double = 0
    private var nextStepAt: Double = 0
    private var step = 0

    init() {
        voices = Array(repeating: Voice(), count: voiceCount)
        let format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 2)!
        source = AVAudioSourceNode { [weak self] _, _, frameCount, audioBufferList -> OSStatus in
            guard let self else { return noErr }
            self.render(frameCount: Int(frameCount), abl: audioBufferList)
            return noErr
        }
        engine.attach(source)
        engine.connect(source, to: engine.mainMixerNode, format: format)
        engine.mainMixerNode.outputVolume = 0.8
    }

    func startEngine() {
        guard !running else { return }
        do {
            let session = AVAudioSession.sharedInstance()
            // Ambient: the game never interrupts the user's own music.
            try session.setCategory(.ambient, mode: .default, options: [.mixWithOthers])
            try session.setActive(true)
            try engine.start()
            running = true
        } catch {
            running = false
        }
    }

    func stopEngine() {
        guard running else { return }
        engine.stop()
        try? AVAudioSession.sharedInstance().setActive(false)
        running = false
    }

    // MARK: - Emitting

    private func emit(_ c: Command) {
        guard soundOn || c.music, running else { return }
        pendingLock.lock()
        if pending.count < 96 { pending.append(c) }
        pendingLock.unlock()
    }

    private func tone(_ wave: Wave, _ f0: Double, _ f1: Double, _ dur: Double,
                      _ amp: Double, delay: Double = 0, lp: Double = 1, music: Bool = false) {
        emit(Command(wave: wave, f0: f0, f1: f1, duration: dur,
                     amp: amp, lpCoeff: lp, delay: delay, music: music))
    }

    private func noise(_ dur: Double, _ amp: Double, lp: Double, delay: Double = 0, music: Bool = false) {
        emit(Command(wave: .noise, f0: 0, f1: 0, duration: dur,
                     amp: amp, lpCoeff: lp, delay: delay, music: music))
    }

    // MARK: - Game sounds

    func flipper()  { noise(0.045, 0.22, lp: 0.55); tone(.triangle, 150, 60, 0.07, 0.16) }
    func bumper()   { tone(.sine, 430, 960, 0.11, 0.34); tone(.square, 220, 520, 0.08, 0.08); noise(0.05, 0.09, lp: 0.85) }
    func slingshot(){ tone(.square, 340, 110, 0.075, 0.18); noise(0.05, 0.14, lp: 0.7) }
    func target()   { tone(.square, 880, 880, 0.055, 0.16); tone(.square, 1320, 1320, 0.05, 0.08, delay: 0.05) }
    func dropTarget(){ tone(.saw, 700, 210, 0.13, 0.20); noise(0.09, 0.10, lp: 0.5) }
    func rollover() { tone(.sine, 1250, 1250, 0.07, 0.16); tone(.sine, 1870, 1870, 0.09, 0.07, delay: 0.045) }
    func launch()   { noise(0.42, 0.22, lp: 0.25); tone(.saw, 90, 340, 0.32, 0.11) }
    func drain()    { tone(.saw, 320, 55, 0.65, 0.18); tone(.sine, 160, 40, 0.7, 0.11) }
    func ballSaved(){ tone(.square, 659.25, 659.25, 0.1, 0.13); tone(.square, 880, 880, 0.16, 0.13, delay: 0.09) }
    func click()    { noise(0.02, 0.09, lp: 0.9) }
    func tilt()     { for i in 0..<3 { tone(.saw, 120 + Double(i) * 23, 70, 0.45, 0.12, delay: Double(i) * 0.02) }
                      noise(0.5, 0.13, lp: 0.4) }
    func bank()     { for (i, f) in [392.0, 493.88, 587.33, 783.99].enumerated() {
                          tone(.saw, f, f, 0.18, 0.13, delay: Double(i) * 0.06) } }
    func saucer()   { for (i, f) in [523.25, 659.25, 783.99, 1046.5].enumerated() {
                          tone(.triangle, f, f, 0.16, 0.16, delay: Double(i) * 0.055) } }
    func fanfare()  { for (i, f) in [523.25, 659.25, 783.99, 1046.5, 1318.5, 1568.0].enumerated() {
                          tone(.square, f, f, 0.20, 0.12, delay: Double(i) * 0.085)
                          tone(.saw, f / 2, f / 2, 0.20, 0.06, delay: Double(i) * 0.085) } }
    func multiball(){ for i in 0..<5 {
                          tone(.saw, 180, 1500, 0.30, 0.12, delay: Double(i) * 0.14)
                          noise(0.30, 0.07, lp: 0.6, delay: Double(i) * 0.14) } }
    func gameOver() { for (i, f) in [440.0, 349.23, 293.66, 220.0].enumerated() {
                          tone(.saw, f, f, 0.42, 0.13, delay: Double(i) * 0.19)
                          tone(.triangle, f / 2, f / 2, 0.5, 0.10, delay: Double(i) * 0.19) } }
    func wallHit(_ speed: Double) {
        let a = min(0.13, speed / 9000)
        if a > 0.02 { noise(0.035, a, lp: 0.9) }
    }

    // MARK: - Music

    func startMusic() {
        guard musicOn, running else { return }
        musicPlaying = true
        musicGainTarget = 1
        step = 0
        nextStepAt = sampleClock
    }

    func stopMusic() {
        musicPlaying = false
        musicGainTarget = 0
    }

    /// 4-bar loop in A minor: Am – F – C – G, with bass, arpeggio, pad, lead
    /// and drums, exactly like the web build's sequencer.
    private static let chords: [[Double]] = [
        [220.00, 261.63, 329.63],   // Am
        [174.61, 220.00, 261.63],   // F
        [261.63, 329.63, 392.00],   // C
        [196.00, 246.94, 293.66]    // G
    ]
    private static let roots: [Double] = [55.00, 43.65, 65.41, 49.00]
    private static let arpPattern = [0, 1, 2, 1, 0, 2, 1, 2, 0, 1, 2, 1, 2, 1, 0, 1]
    private static let bassPattern = [1, 0, 0, 1, 0, 0, 1, 0, 1, 0, 0, 1, 0, 0, 1, 0]
    private static let lead: [[(Int, Double, Int)]] = [
        [(0, 659.25, 2), (4, 523.25, 2), (6, 440.00, 4), (12, 493.88, 2), (14, 523.25, 2)],
        [(0, 587.33, 4), (6, 523.25, 2), (8, 493.88, 4), (14, 440.00, 2)],
        [(0, 698.46, 2), (2, 659.25, 2), (4, 523.25, 4), (10, 440.00, 6)],
        [(0, 783.99, 4), (6, 698.46, 2), (8, 659.25, 6)],
        [(0, 523.25, 2), (2, 659.25, 2), (4, 783.99, 4), (10, 659.25, 4)],
        [(0, 880.00, 4), (6, 783.99, 2), (8, 659.25, 6)],
        [(0, 587.33, 2), (2, 493.88, 2), (4, 392.00, 4), (10, 493.88, 4)],
        [(0, 587.33, 8), (10, 698.46, 4)]
    ]

    private func emitStep(_ s: Int, secondsPerStep spb: Double) {
        let bar = s / 16, b16 = s % 16
        let chordIndex = (bar / 2) % 4
        let chord = Self.chords[chordIndex]
        let root = Self.roots[chordIndex]

        // drums
        if b16 == 0 || b16 == 6 || b16 == 10 {
            tone(.sine, 150, 45, 0.19, 0.42, music: true)
        }
        if b16 == 4 || b16 == 12 { noise(0.13, 0.16, lp: 0.75, music: true) }
        if b16 % 2 == 0 { noise(0.032, b16 % 4 == 0 ? 0.05 : 0.028, lp: 0.98, music: true) }

        // bass
        if Self.bassPattern[b16] == 1 {
            tone(.saw, root * (b16 % 8 == 3 ? 2 : 1), root * (b16 % 8 == 3 ? 2 : 1),
                 0.20, 0.17, lp: 0.20, music: true)
        }
        if b16 == 0 { tone(.sine, root, root, 0.44, 0.14, music: true) }

        // arpeggio
        let arp = chord[Self.arpPattern[b16]] * 2
        tone(.square, arp, arp, 0.10, 0.045, lp: 0.6, music: true)

        // pad, once a bar
        if b16 == 0 {
            for f in chord { tone(.saw, f, f, spb * 15, 0.035, lp: 0.18, music: true) }
        }

        // lead
        for (st, f, dur) in Self.lead[bar % 8] where st == b16 {
            tone(.saw, f, f, spb * Double(dur) * 0.92, 0.07, lp: 0.55, music: true)
            tone(.triangle, f, f, spb * Double(dur) * 0.92, 0.06, music: true)
        }
    }

    // MARK: - Render

    private func render(frameCount: Int, abl: UnsafeMutablePointer<AudioBufferList>) {
        let buffers = UnsafeMutableAudioBufferListPointer(abl)

        // Drain the command queue into scheduled events.
        pendingLock.lock()
        if !pending.isEmpty {
            for c in pending {
                scheduled.append((fireAt: sampleClock + c.delay * sampleRate, cmd: c))
            }
            pending.removeAll(keepingCapacity: true)
        }
        pendingLock.unlock()

        let bpm = 126.0
        let secondsPerStep = 60.0 / bpm / 4
        let stepSamplesD = secondsPerStep * sampleRate

        for frame in 0..<frameCount {
            // sequencer
            if musicPlaying && sampleClock >= nextStepAt {
                emitStep(step, secondsPerStep: secondsPerStep)
                step = (step + 1) % 128
                nextStepAt += stepSamplesD
                // pull the freshly queued music commands in immediately
                pendingLock.lock()
                for c in pending {
                    scheduled.append((fireAt: sampleClock + c.delay * sampleRate, cmd: c))
                }
                pending.removeAll(keepingCapacity: true)
                pendingLock.unlock()
            }

            // start any due voices
            var i = scheduled.count - 1
            while i >= 0 {
                if scheduled[i].fireAt <= sampleClock {
                    startVoice(scheduled[i].cmd)
                    scheduled.remove(at: i)
                }
                i -= 1
            }

            musicGain += (musicGainTarget - musicGain) * 0.00004

            var sample = 0.0
            for v in 0..<voiceCount where voices[v].active {
                sample += tickVoice(&voices[v])
            }
            sample = tanh(sample * 0.9) * 0.5

            for buffer in buffers {
                let ptr = buffer.mData!.assumingMemoryBound(to: Float.self)
                ptr[frame] = Float(sample)
            }
            sampleClock += 1
        }
    }

    private func startVoice(_ c: Command) {
        var slot = -1
        var quietest = Double.greatestFiniteMagnitude
        for i in 0..<voiceCount {
            if !voices[i].active { slot = i; break }
            if voices[i].env < quietest { quietest = voices[i].env; slot = i }
        }
        guard slot >= 0 else { return }

        let samples = max(1, Int(c.duration * sampleRate))
        var v = Voice()
        v.active = true
        v.wave = c.wave
        v.phase = 0
        v.freq = c.f0
        v.freqTarget = c.f1
        v.freqGlide = c.f1 == c.f0 ? 0 : pow(max(c.f1, 1) / max(c.f0, 1), 1 / Double(samples))
        v.amp = c.amp * (c.music ? musicGain * 0.55 : 1)
        v.env = 0
        v.attack = 1.0 / max(1, 0.008 * sampleRate)
        v.decay = pow(0.0008, 1 / Double(samples))
        v.samplesLeft = samples
        v.lpCoeff = c.lpCoeff
        v.lp = 0
        voices[slot] = v
    }

    private func tickVoice(_ v: inout Voice) -> Double {
        if v.samplesLeft <= 0 { v.active = false; return 0 }

        if v.env < 1 { v.env = min(1, v.env + v.attack) }
        let tail = Double(v.samplesLeft)
        let envelope = v.env * min(1, tail / (0.004 * sampleRate))

        var s: Double
        switch v.wave {
        case .sine:     s = sin(v.phase * 2 * .pi)
        case .square:   s = v.phase < 0.5 ? 1 : -1
        case .saw:      s = 2 * v.phase - 1
        case .triangle: s = 4 * abs(v.phase - 0.5) - 1
        case .noise:    s = Double.random(in: -1...1)
        }

        if v.lpCoeff < 1 {
            v.lp += (s - v.lp) * v.lpCoeff
            s = v.lp
        }

        if v.freqGlide > 0 { v.freq *= v.freqGlide }
        v.phase += v.freq / sampleRate
        if v.phase >= 1 { v.phase -= floor(v.phase) }

        v.amp *= v.decay
        v.samplesLeft -= 1
        return s * v.amp * envelope
    }
}
