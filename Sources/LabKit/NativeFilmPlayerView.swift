import AVFoundation
import Observation
import SwiftUI

@Observable
final class FilmAudioController: NSObject, AVAudioPlayerDelegate {
    private var player: AVAudioPlayer?
    private var timer: Timer?
    private let audioURL: URL
    let timing: FilmTiming

    var isPlaying: Bool = false
    var isScrubbing: Bool = false
    var currentTime: Double = 0
    var rate: Float = 1.0 {
        didSet {
            player?.rate = rate
        }
    }
    var hasEnded: Bool = false

    init(film: FilmAsset, initialRate: Float = 1.0) {
        self.audioURL = film.audioURL
        self.timing = film.timing
        self.rate = initialRate
        super.init()
    }

    deinit {
        timer?.invalidate()
    }

    private func startTimer() {
        timer?.invalidate()
        let t = Timer(timeInterval: 1.0 / 20.0, repeats: true) { [weak self] _ in
            guard let self, self.isPlaying, !self.isScrubbing, let player = self.player else { return }
            self.currentTime = player.currentTime
        }
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }

    private func stopTimer() {
        timer?.invalidate()
        timer = nil
    }

    private func ensurePlayerLoaded() {
        guard player == nil else { return }
        do {
            try AVAudioSession.sharedInstance().setCategory(.playback, mode: .spokenAudio)
            try AVAudioSession.sharedInstance().setActive(true)
            let p = try AVAudioPlayer(contentsOf: audioURL)
            p.enableRate = true
            p.rate = rate
            p.delegate = self
            p.prepareToPlay()
            self.player = p
        } catch {
            self.player = nil
        }
    }

    func togglePlay() {
        ensurePlayerLoaded()
        guard let player else { return }
        if isPlaying {
            player.pause()
            currentTime = player.currentTime
            isPlaying = false
            stopTimer()
        } else {
            if hasEnded || currentTime >= timing.duration - 0.1 {
                player.currentTime = 0
                currentTime = 0
                hasEnded = false
            }
            player.currentTime = currentTime
            player.rate = rate
            if player.play() {
                isPlaying = true
                startTimer()
            }
        }
    }

    func seek(to time: Double) {
        let clamped = max(0, min(timing.duration, time))
        player?.currentTime = clamped
        currentTime = clamped
        hasEnded = false
    }

    func stop() {
        stopTimer()
        player?.stop()
        isPlaying = false
    }

    func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        DispatchQueue.main.async {
            self.stopTimer()
            self.isPlaying = false
            self.hasEnded = true
            self.currentTime = self.timing.duration
        }
    }
}

/// Native AVAudioPlayer + synchronized 16:9 vector stage, live captions, speed selector, and transcript sheet.
struct NativeFilmPlayerView: View {
    let title: String
    let film: FilmAsset
    var settings: AppSettings

    @State private var controller: FilmAudioController
    @State private var showTranscript = false
    @State private var isFullscreen = false

    init(title: String, film: FilmAsset, settings: AppSettings) {
        self.title = title
        self.film = film
        self.settings = settings
        _controller = State(initialValue: FilmAudioController(film: film, initialRate: settings.playbackRate))
    }

    private var activeCaption: String? {
        guard settings.captionsEnabled else { return nil }
        let t = controller.currentTime
        return film.timing.captions.first(where: { t >= $0.start && t <= $0.end })?.text
    }

    private var activeLineIndex: Int {
        let t = controller.currentTime
        if let idx = film.timing.lines.lastIndex(where: { t >= $0.start }) {
            return idx
        }
        return 0
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            stageView(compact: true)

            if let caption = activeCaption {
                Divider().overlay(LabTheme.border)
                Text(caption)
                    .font(.footnote)
                    .foregroundStyle(LabTheme.foreground)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(LabTheme.sunken)
            }

            Divider().overlay(LabTheme.border)
            controlsBar
        }
        .background(LabTheme.card)
        .clipShape(RoundedRectangle(cornerRadius: LabTheme.cornerRadius))
        .overlay(
            RoundedRectangle(cornerRadius: LabTheme.cornerRadius)
                .stroke(LabTheme.border, lineWidth: 1)
        )
        .onDisappear {
            controller.stop()
        }
        .sheet(isPresented: $showTranscript) {
            NavigationStack {
                List {
                    ForEach(Array(film.timing.lines.enumerated()), id: \.element.id) { idx, line in
                        Button {
                            controller.seek(to: line.start)
                            if !controller.isPlaying { controller.togglePlay() }
                            showTranscript = false
                        } label: {
                            HStack(alignment: .top, spacing: 10) {
                                Text(clockString(line.start))
                                    .font(.caption.monospacedDigit())
                                    .foregroundStyle(idx == activeLineIndex ? LabTheme.Trace.current : LabTheme.faintForeground)
                                    .frame(width: 40, alignment: .leading)
                                Text(line.text)
                                    .font(.subheadline)
                                    .foregroundStyle(idx == activeLineIndex ? LabTheme.foreground : LabTheme.mutedForeground)
                                    .fontWeight(idx == activeLineIndex ? .medium : .regular)
                            }
                            .padding(.vertical, 4)
                        }
                    }
                }
                .navigationTitle("讲解文字稿")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("完成") { showTranscript = false }
                    }
                }
            }
            .presentationDetents([.medium, .large])
        }
        .fullScreenCover(isPresented: $isFullscreen) {
            NavigationStack {
                VStack(spacing: 16) {
                    Spacer()
                    stageView(compact: false)
                    if let caption = activeCaption {
                        Text(caption)
                            .font(.body)
                            .foregroundStyle(LabTheme.foreground)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 24)
                    }
                    controlsBar
                        .padding(.horizontal, 16)
                    Spacer()
                }
                .background(LabTheme.background)
                .navigationTitle(title)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("退出全屏") { isFullscreen = false }
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func stageView(compact: Bool) -> some View {
        let t = controller.currentTime
        let progress = film.timing.duration > 0 ? min(1, max(0, t / film.timing.duration)) : 0
        let lines = film.timing.lines
        let currentLine = lines.indices.contains(activeLineIndex) ? lines[activeLineIndex] : nil
        let activeBeats = film.timing.beats.filter { abs(t - $0.value) < 1.4 }.keys.sorted()

        ZStack {
            LabTheme.sunken

            // Animated subtle signal wave & beat visualization
            Canvas { ctx, size in
                let midY = size.height * 0.78
                var wave = Path()
                let amp: CGFloat = controller.isPlaying ? 12 : 4
                let steps = 80
                for i in 0...steps {
                    let frac = CGFloat(i) / CGFloat(steps)
                    let x = frac * size.width
                    let phase = Double(frac) * 10.0 - t * 3.5
                    let y = midY + CGFloat(sin(phase)) * amp * sin(frac * .pi)
                    if i == 0 { wave.move(to: CGPoint(x: x, y: y)) }
                    else { wave.addLine(to: CGPoint(x: x, y: y)) }
                }
                ctx.stroke(wave, with: .color(LabTheme.Trace.current.opacity(0.35)), lineWidth: 2)

                // Progress hairline along bottom
                var bar = Path()
                bar.move(to: CGPoint(x: 0, y: size.height - 1.5))
                bar.addLine(to: CGPoint(x: size.width * CGFloat(progress), y: size.height - 1.5))
                ctx.stroke(bar, with: .color(LabTheme.Trace.voltage), lineWidth: 3)
            }

            VStack(spacing: compact ? 8 : 14) {
                HStack {
                    Label("课前语音讲解", systemImage: "waveform")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(LabTheme.faintForeground)
                    Spacer()
                    Text("\(activeLineIndex + 1) / \(max(1, lines.count))")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(LabTheme.faintForeground)
                }

                Spacer(minLength: 0)

                Text(title)
                    .font(compact ? .title3.weight(.semibold) : .title.weight(.semibold))
                    .foregroundStyle(LabTheme.foreground)
                    .multilineTextAlignment(.center)

                if let currentLine {
                    Text(currentLine.text)
                        .font(compact ? .subheadline : .title3)
                        .foregroundStyle(LabTheme.mutedForeground)
                        .multilineTextAlignment(.center)
                        .lineLimit(3)
                        .animation(.easeOut(duration: 0.2), value: currentLine.id)
                }

                if !activeBeats.isEmpty {
                    HStack(spacing: 6) {
                        ForEach(activeBeats.prefix(3), id: \.self) { beat in
                            Text(beat)
                                .font(.caption2.monospaced())
                                .padding(.horizontal, 7)
                                .padding(.vertical, 2)
                                .background(LabTheme.Trace.voltage.opacity(0.14))
                                .foregroundStyle(LabTheme.Trace.voltage)
                                .clipShape(Capsule())
                        }
                    }
                }

                Spacer(minLength: 0)
            }
            .padding(compact ? 14 : 24)
        }
        .aspectRatio(16.0 / 9.0, contentMode: .fit)
        .contentShape(Rectangle())
        .onTapGesture {
            controller.togglePlay()
        }
    }

    private var controlsBar: some View {
        HStack(spacing: 10) {
            Button {
                controller.togglePlay()
            } label: {
                Image(systemName: controller.hasEnded ? "arrow.counterclockwise" : (controller.isPlaying ? "pause.fill" : "play.fill"))
                    .font(.subheadline.weight(.semibold))
                    .frame(width: 32, height: 32)
            }
            .buttonStyle(.plain)
            .foregroundStyle(LabTheme.foreground)

            Text(clockString(controller.currentTime))
                .font(.caption.monospacedDigit())
                .foregroundStyle(LabTheme.mutedForeground)
                .frame(width: 36, alignment: .leading)

            Slider(
                value: Binding(
                    get: { controller.currentTime },
                    set: { controller.seek(to: $0) }
                ),
                in: 0...max(0.1, film.timing.duration),
                onEditingChanged: { editing in
                    controller.isScrubbing = editing
                }
            )
            .tint(LabTheme.primary)

            Text(clockString(film.timing.duration))
                .font(.caption.monospacedDigit())
                .foregroundStyle(LabTheme.faintForeground)
                .frame(width: 36, alignment: .trailing)

            Menu {
                ForEach([Float(0.75), 1.0, 1.25, 1.5], id: \.self) { r in
                    Button {
                        controller.rate = r
                        settings.playbackRate = r
                    } label: {
                        HStack {
                            Text(r == 1.0 ? "1.0× 正常" : "\(String(format: "%.2g", r))×")
                            if abs(controller.rate - r) < 0.01 {
                                Image(systemName: "checkmark")
                            }
                        }
                    }
                }
            } label: {
                Text("\(String(format: "%.2g", controller.rate))×")
                    .font(.caption.monospacedDigit().weight(.medium))
                    .padding(.horizontal, 6)
                    .padding(.vertical, 4)
                    .background(LabTheme.muted)
                    .clipShape(RoundedRectangle(cornerRadius: 5))
            }
            .foregroundStyle(LabTheme.foreground)

            Button {
                showTranscript = true
            } label: {
                Image(systemName: "text.alignleft")
                    .font(.subheadline)
                    .frame(width: 28, height: 28)
            }
            .buttonStyle(.plain)
            .foregroundStyle(LabTheme.mutedForeground)
            .accessibilityLabel("文字稿")

            Button {
                isFullscreen.toggle()
            } label: {
                Image(systemName: isFullscreen ? "arrow.down.right.and.arrow.up.left" : "arrow.up.left.and.arrow.down.right")
                    .font(.subheadline)
                    .frame(width: 28, height: 28)
            }
            .buttonStyle(.plain)
            .foregroundStyle(LabTheme.mutedForeground)
            .accessibilityLabel("全屏")
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
    }

    private func clockString(_ seconds: Double) -> String {
        let v = max(0, Int(seconds.rounded()))
        return "\(v / 60):\(String(format: "%02d", v % 60))"
    }
}
