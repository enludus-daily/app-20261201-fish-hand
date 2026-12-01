import AVFoundation

/// 効果音（端末の中で作る。録音したファイルは持たない）。
/// 夕暮れの湖：押す木のコト、投げて水に落ちるポチャ、大物のバシャッと上がる音、長靴のボコッ、
/// 点を数えるカチカチ、点が決まるチリン、湖を超えた鐘、全部超えたファンファーレ、届かなかった下がる音。
/// 消音スイッチに従い、ほかのアプリの音と混ぜる（.ambient）
@MainActor
final class SoundBox {
    static let shared = SoundBox()

    enum Cue: Hashable {
        case tap, splash, big, boot, tick, score, bigScore, clear, fanfare, lose, nope, reel
    }

    private let engine = AVAudioEngine()
    private var players: [AVAudioPlayerNode] = []
    private var buffers: [Cue: AVAudioPCMBuffer] = [:]
    private var nextPlayer = 0
    private var prepared = false
    private let rate = 44_100.0
    private lazy var format = AVAudioFormat(standardFormatWithSampleRate: rate, channels: 1)

    /// 音量の段階：押す 0.3・投げる 0.5・知らせ 0.6〜0.7・お祝い 0.8
    private func volume(_ cue: Cue) -> Float {
        switch cue {
        case .tap, .tick: 0.3
        case .splash, .reel: 0.5
        case .boot, .nope, .lose: 0.6
        case .big, .score: 0.7
        case .bigScore, .clear, .fanfare: 0.8
        }
    }

    private func prepare() -> Bool {
        if prepared { return engine.isRunning || ((try? engine.start()) != nil) }
        guard let format else { return false }
        try? AVAudioSession.sharedInstance().setCategory(.ambient, options: [.mixWithOthers])
        for _ in 0..<8 {
            let p = AVAudioPlayerNode()
            engine.attach(p)
            engine.connect(p, to: engine.mainMixerNode, format: format)
            players.append(p)
        }
        prepared = true
        return (try? engine.start()) != nil
    }

    func play(_ cue: Cue, on: Bool) {
        guard on, prepare(), engine.isRunning else { return }
        let buffer: AVAudioPCMBuffer
        if let b = buffers[cue] {
            buffer = b
        } else {
            guard let b = make(cue) else { return }
            buffers[cue] = b
            buffer = b
        }
        let player = players[nextPlayer]
        nextPlayer = (nextPlayer + 1) % players.count
        player.stop()
        player.volume = volume(cue)
        player.scheduleBuffer(buffer, at: nil, options: [])
        player.play()
    }

    private struct Tone {
        var freq: Double
        var amp: Double
        var decay: Double
        var delay: Double = 0
        var glide: Double? = nil
    }

    private func make(_ cue: Cue) -> AVAudioPCMBuffer? {
        switch cue {
        case .tap:
            // 木のコト
            return render(0.07, noise: 0.05, noiseDecay: 140, tones: [Tone(freq: 980, amp: 0.18, decay: 70)])
        case .splash:
            // ポチャ（下がる水の音）
            return render(0.3, noise: 0.12, noiseDecay: 22, tones: [Tone(freq: 900, amp: 0.2, decay: 14, glide: 380)])
        case .big:
            // バシャッ＋上がる 2 音
            return render(0.6, noise: 0.25, noiseDecay: 9, tones: [Tone(freq: 523, amp: 0.18, decay: 6, delay: 0.08), Tone(freq: 784, amp: 0.18, decay: 5, delay: 0.18)])
        case .boot:
            // ボコッ
            return render(0.3, noise: 0.06, noiseDecay: 30, tones: [Tone(freq: 150, amp: 0.32, decay: 12, glide: 95)])
        case .tick:
            return render(0.06, noise: 0, tones: [Tone(freq: 1760, amp: 0.14, decay: 60)])
        case .score:
            // チリン
            return render(0.7, noise: 0, tones: [Tone(freq: 1319, amp: 0.16, decay: 6), Tone(freq: 1976, amp: 0.1, decay: 7, delay: 0.05)])
        case .bigScore:
            let notes = [784.0, 1047.0, 1319.0, 1568.0]
            return render(1.1, noise: 0, tones: notes.enumerated().map { i, f in Tone(freq: f, amp: 0.16, decay: 4, delay: Double(i) * 0.07) })
        case .clear:
            // 湖を超えた鐘（ソ・ド）
            return render(1.4, noise: 0, tones: [Tone(freq: 784, amp: 0.2, decay: 2.6), Tone(freq: 1047, amp: 0.2, decay: 2.4, delay: 0.22)])
        case .fanfare:
            let notes = [523.0, 659.0, 784.0, 1047.0, 988.0, 1047.0]
            return render(1.6, noise: 0, tones: notes.enumerated().map { i, f in Tone(freq: f, amp: 0.18, decay: 3.5, delay: Double(i) * 0.11) })
        case .lose:
            let notes = [392.0, 349.0, 311.0]
            return render(1.2, noise: 0, tones: notes.enumerated().map { i, f in Tone(freq: f, amp: 0.18, decay: 3, delay: Double(i) * 0.2) })
        case .nope:
            return render(0.25, noise: 0.03, noiseDecay: 30, tones: [Tone(freq: 196, amp: 0.25, decay: 10), Tone(freq: 185, amp: 0.15, decay: 10)])
        case .reel:
            // リールを巻くジジジ
            return render(0.35, noise: 0.14, noiseDecay: 6, tones: [Tone(freq: 2400, amp: 0.04, decay: 8)])
        }
    }

    private func render(_ seconds: Double, noise: Double, noiseDecay: Double = 60, tones: [Tone]) -> AVAudioPCMBuffer? {
        guard let format else { return nil }
        let frames = AVAudioFrameCount(seconds * rate)
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frames), let data = buffer.floatChannelData?[0] else { return nil }
        buffer.frameLength = frames
        var rng = SeededRandom(seed: 27)
        var phases = Array(repeating: 0.0, count: tones.count)
        for i in 0..<Int(frames) {
            let t = Double(i) / rate
            var v = 0.0
            for (k, p) in tones.enumerated() where t >= p.delay {
                let local = t - p.delay
                var f = p.freq
                if let to = p.glide {
                    let x = min(1, local / max(0.01, seconds - p.delay))
                    f = p.freq + (to - p.freq) * x
                }
                phases[k] += 2 * .pi * f / rate
                let attack = min(1, local / 0.003)
                v += sin(phases[k]) * p.amp * exp(-local * p.decay) * attack
            }
            if noise > 0 {
                v += ((Double(rng.next() >> 11) / Double(1 << 53)) * 2 - 1) * noise * exp(-t * noiseDecay)
            }
            let tail = min(1, (seconds - t) / 0.01)
            data[i] = Float(max(-1, min(1, v * tail)))
        }
        return buffer
    }
}
