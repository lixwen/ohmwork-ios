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

    func skip(by delta: Double) {
        seek(to: currentTime + delta)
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

/// Native AVAudioPlayer + synchronized 16:9 vector stage, live captions, speed selector, transcript sheet, and immersive landscape fullscreen.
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
            ZStack {
                FilmStageCanvas(
                    title: title,
                    film: film,
                    currentTime: controller.currentTime,
                    isPlaying: controller.isPlaying,
                    activeLineIndex: activeLineIndex,
                    compact: true
                )
                .aspectRatio(16.0 / 9.0, contentMode: .fit)

                if !controller.isPlaying {
                    Circle()
                        .fill(.ultraThinMaterial)
                        .frame(width: 48, height: 48)
                        .overlay(
                            Image(systemName: controller.hasEnded ? "arrow.counterclockwise" : "play.fill")
                                .font(.title3.weight(.semibold))
                                .foregroundStyle(LabTheme.foreground)
                                .offset(x: controller.hasEnded ? 0 : 1.5)
                        )
                        .shadow(color: .black.opacity(0.12), radius: 6, y: 2)
                }
            }
            .contentShape(Rectangle())
            .onTapGesture {
                controller.togglePlay()
            }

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
                                Text(Self.clockString(line.start))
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
            FullscreenFilmPlayerView(
                title: title,
                film: film,
                controller: controller,
                settings: settings,
                isPresented: $isFullscreen
            )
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

            Text(Self.clockString(controller.currentTime))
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

            Text(Self.clockString(film.timing.duration))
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
                isFullscreen = true
            } label: {
                Image(systemName: "arrow.up.left.and.arrow.down.right")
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

    static func clockString(_ seconds: Double) -> String {
        let v = max(0, Int(seconds.rounded()))
        return "\(v / 60):\(String(format: "%02d", v % 60))"
    }
}

// MARK: - Shared Stage Canvas

private struct FilmStageCanvas: View {
    let title: String
    let film: FilmAsset
    let currentTime: Double
    let isPlaying: Bool
    let activeLineIndex: Int
    let compact: Bool
    var cinemaDark: Bool = false

    var body: some View {
        let lines = film.timing.lines
        let currentLine = lines.indices.contains(activeLineIndex) ? lines[activeLineIndex] : nil
        let activeBeats = film.timing.beats.filter { abs(currentTime - $0.value) < 1.4 }.keys.sorted()
        let progress = film.timing.duration > 0 ? min(1, max(0, currentTime / film.timing.duration)) : 0

        let bgColor = cinemaDark ? Color(hex: 0x111214) : LabTheme.sunken
        let titleColor = cinemaDark ? Color.white : LabTheme.foreground
        let subtitleColor = cinemaDark ? Color.white.opacity(0.78) : LabTheme.mutedForeground
        let metaColor = cinemaDark ? Color.white.opacity(0.55) : LabTheme.faintForeground

        ZStack {
            bgColor

            Canvas { ctx, size in
                let midY = size.height * (compact ? 0.78 : 0.72)
                var wave = Path()
                let amp: CGFloat = isPlaying ? (compact ? 12 : 20) : (compact ? 4 : 7)
                let steps = 96
                for i in 0...steps {
                    let frac = CGFloat(i) / CGFloat(steps)
                    let x = frac * size.width
                    let phase = Double(frac) * 10.0 - currentTime * 3.5
                    let y = midY + CGFloat(sin(phase)) * amp * sin(frac * .pi)
                    if i == 0 { wave.move(to: CGPoint(x: x, y: y)) }
                    else { wave.addLine(to: CGPoint(x: x, y: y)) }
                }
                ctx.stroke(wave, with: .color(LabTheme.Trace.current.opacity(cinemaDark ? 0.45 : 0.35)), lineWidth: compact ? 2 : 2.5)

                if compact {
                    var bar = Path()
                    bar.move(to: CGPoint(x: 0, y: size.height - 1.5))
                    bar.addLine(to: CGPoint(x: size.width * CGFloat(progress), y: size.height - 1.5))
                    ctx.stroke(bar, with: .color(LabTheme.Trace.voltage), lineWidth: 3)
                }
            }

            VStack(spacing: compact ? 8 : 16) {
                if compact {
                    HStack {
                        Label("课前语音讲解", systemImage: "waveform")
                            .font(.caption.weight(.medium))
                            .foregroundStyle(metaColor)
                        Spacer()
                        Text("\(activeLineIndex + 1) / \(max(1, lines.count))")
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(metaColor)
                    }
                }

                Spacer(minLength: 0)

                Text(title)
                    .font(compact ? .title3.weight(.semibold) : .largeTitle.weight(.bold))
                    .foregroundStyle(titleColor)
                    .multilineTextAlignment(.center)

                if let currentLine {
                    Text(currentLine.text)
                        .font(compact ? .subheadline : .title2)
                        .foregroundStyle(subtitleColor)
                        .multilineTextAlignment(.center)
                        .lineLimit(compact ? 3 : 4)
                        .frame(maxWidth: compact ? .infinity : 680)
                        .animation(.easeOut(duration: 0.2), value: currentLine.id)
                }

                if !activeBeats.isEmpty {
                    HStack(spacing: 8) {
                        ForEach(activeBeats.prefix(3), id: \.self) { beat in
                            Text(beat)
                                .font((compact ? Font.caption2 : Font.caption).monospaced())
                                .padding(.horizontal, compact ? 7 : 10)
                                .padding(.vertical, compact ? 2 : 4)
                                .background(LabTheme.Trace.voltage.opacity(cinemaDark ? 0.24 : 0.14))
                                .foregroundStyle(LabTheme.Trace.voltage)
                                .clipShape(Capsule())
                        }
                    }
                }

                Spacer(minLength: 0)
            }
            .padding(compact ? 14 : 32)
        }
    }
}

// MARK: - Immersive Fullscreen Cinema Player

private struct FullscreenFilmPlayerView: View {
    let title: String
    let film: FilmAsset
    var controller: FilmAudioController
    var settings: AppSettings
    @Binding var isPresented: Bool

    @State private var showControls: Bool = true
    @State private var showTranscriptDrawer: Bool = false
    @State private var hideTask: Task<Void, Never>? = nil
    @State private var dragOffsetY: CGFloat = 0
    @State private var transportHapticTick: Int = 0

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
        ZStack {
            Color(hex: 0x111214).ignoresSafeArea()

            // Full-bleed stage
            FilmStageCanvas(
                title: title,
                film: film,
                currentTime: controller.currentTime,
                isPlaying: controller.isPlaying,
                activeLineIndex: activeLineIndex,
                compact: false,
                cinemaDark: true
            )
            .ignoresSafeArea()
            .contentShape(Rectangle())
            .onTapGesture {
                if showTranscriptDrawer {
                    withAnimation(.easeOut(duration: 0.2)) {
                        showTranscriptDrawer = false
                    }
                } else {
                    withAnimation(.easeInOut(duration: 0.22)) {
                        showControls.toggle()
                    }
                    scheduleAutoHide()
                }
            }

            // Floating HUD + Captions
            VStack(spacing: 0) {
                if showControls {
                    topBar
                        .transition(.move(edge: .top).combined(with: .opacity))
                }

                Spacer()

                if showControls && !showTranscriptDrawer {
                    centerTransport
                        .transition(.scale(scale: 0.92).combined(with: .opacity))
                }

                Spacer()

                if let caption = activeCaption {
                    Text(caption)
                        .font(.callout.weight(.medium))
                        .foregroundStyle(.white)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 8)
                        .background(.black.opacity(0.68))
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                        .padding(.horizontal, 24)
                        .padding(.bottom, showControls ? 10 : 20)
                }

                if showControls {
                    bottomBar
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
            .animation(.easeInOut(duration: 0.22), value: showControls)

            // Slide-over transcript drawer inside fullscreen
            if showTranscriptDrawer {
                HStack(spacing: 0) {
                    Color.black.opacity(0.35)
                        .ignoresSafeArea()
                        .onTapGesture {
                            withAnimation(.easeOut(duration: 0.22)) {
                                showTranscriptDrawer = false
                            }
                            scheduleAutoHide()
                        }

                    transcriptDrawer
                        .transition(.move(edge: .trailing))
                }
                .zIndex(10)
            }
        }
        .offset(y: max(0, dragOffsetY))
        .gesture(
            DragGesture(minimumDistance: 24)
                .onChanged { value in
                    if !showTranscriptDrawer && value.translation.height > 0 && abs(value.translation.height) > abs(value.translation.width) {
                        dragOffsetY = value.translation.height * 0.65
                    }
                }
                .onEnded { value in
                    if !showTranscriptDrawer && value.translation.height > 90 {
                        isPresented = false
                    } else {
                        withAnimation(.spring(response: 0.28, dampingFraction: 0.85)) {
                            dragOffsetY = 0
                        }
                    }
                }
        )
        .statusBarHidden(true)
        .persistentSystemOverlays(.hidden)
        .preferredColorScheme(.dark)
        .onAppear {
            OrientationManager.shared.setFullscreen(true)
            scheduleAutoHide()
        }
        .onDisappear {
            hideTask?.cancel()
            OrientationManager.shared.setFullscreen(false)
        }
        .onChange(of: controller.isPlaying) { _, _ in
            scheduleAutoHide()
        }
        .onChange(of: controller.isScrubbing) { _, _ in
            scheduleAutoHide()
        }
    }

    private var topBar: some View {
        HStack(spacing: 14) {
            Button {
                isPresented = false
            } label: {
                Image(systemName: "xmark")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(.white)
                    .frame(width: 36, height: 36)
                    .background(.white.opacity(0.14))
                    .clipShape(Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("退出全屏")

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.headline)
                    .foregroundStyle(.white)
                    .lineLimit(1)
                Text("第 \(activeLineIndex + 1) / \(max(1, film.timing.lines.count)) 句")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.white.opacity(0.65))
            }

            Spacer()

            Button {
                settings.captionsEnabled.toggle()
                scheduleAutoHide()
            } label: {
                Image(systemName: settings.captionsEnabled ? "captions.bubble.fill" : "captions.bubble")
                    .font(.body)
                    .foregroundStyle(settings.captionsEnabled ? LabTheme.Trace.voltage : .white.opacity(0.8))
                    .frame(width: 36, height: 36)
                    .background(.white.opacity(0.12))
                    .clipShape(Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(settings.captionsEnabled ? "关闭字幕" : "开启字幕")

            Button {
                withAnimation(.easeOut(duration: 0.22)) {
                    showTranscriptDrawer.toggle()
                }
                hideTask?.cancel()
            } label: {
                Image(systemName: "text.alignleft")
                    .font(.body)
                    .foregroundStyle(showTranscriptDrawer ? LabTheme.Trace.current : .white.opacity(0.9))
                    .frame(width: 36, height: 36)
                    .background(.white.opacity(0.12))
                    .clipShape(Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("文字稿")
        }
        .padding(.horizontal, 20)
        .padding(.top, 12)
        .padding(.bottom, 18)
        .background(
            LinearGradient(
                colors: [.black.opacity(0.75), .clear],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea(edges: .top)
        )
    }

    private var centerTransport: some View {
        HStack(spacing: 36) {
            Button {
                transportHapticTick += 1
                controller.skip(by: -5)
                scheduleAutoHide()
            } label: {
                Image(systemName: "gobackward.5")
                    .font(.title2.weight(.semibold))
                    .foregroundStyle(.white.opacity(0.92))
                    .frame(width: 48, height: 48)
                    .background(.black.opacity(0.35))
                    .clipShape(Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("后退 5 秒")

            Button {
                transportHapticTick += 1
                controller.togglePlay()
                scheduleAutoHide()
            } label: {
                Image(systemName: controller.hasEnded ? "arrow.counterclockwise" : (controller.isPlaying ? "pause.fill" : "play.fill"))
                    .font(.title.weight(.bold))
                    .foregroundStyle(.white)
                    .offset(x: (!controller.isPlaying && !controller.hasEnded) ? 2 : 0)
                    .frame(width: 64, height: 64)
                    .background(.white.opacity(0.2))
                    .overlay(Circle().stroke(.white.opacity(0.3), lineWidth: 1))
                    .clipShape(Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(controller.isPlaying ? "暂停" : "播放")

            Button {
                transportHapticTick += 1
                controller.skip(by: 5)
                scheduleAutoHide()
            } label: {
                Image(systemName: "goforward.5")
                    .font(.title2.weight(.semibold))
                    .foregroundStyle(.white.opacity(0.92))
                    .frame(width: 48, height: 48)
                    .background(.black.opacity(0.35))
                    .clipShape(Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("前进 5 秒")
        }
        .sensoryFeedback(.impact(flexibility: .soft, intensity: 0.7), trigger: transportHapticTick)
    }

    private var bottomBar: some View {
        HStack(spacing: 12) {
            Text(NativeFilmPlayerView.clockString(controller.currentTime))
                .font(.caption.monospacedDigit())
                .foregroundStyle(.white.opacity(0.88))
                .frame(width: 38, alignment: .leading)

            Slider(
                value: Binding(
                    get: { controller.currentTime },
                    set: { controller.seek(to: $0) }
                ),
                in: 0...max(0.1, film.timing.duration),
                onEditingChanged: { editing in
                    controller.isScrubbing = editing
                    scheduleAutoHide()
                }
            )
            .tint(.white)

            Text(NativeFilmPlayerView.clockString(film.timing.duration))
                .font(.caption.monospacedDigit())
                .foregroundStyle(.white.opacity(0.65))
                .frame(width: 38, alignment: .trailing)

            Menu {
                ForEach([Float(0.75), 1.0, 1.25, 1.5], id: \.self) { r in
                    Button {
                        controller.rate = r
                        settings.playbackRate = r
                        scheduleAutoHide()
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
                    .font(.caption.monospacedDigit().weight(.semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 5)
                    .background(.white.opacity(0.16))
                    .clipShape(RoundedRectangle(cornerRadius: 6))
            }

            Button {
                isPresented = false
            } label: {
                Image(systemName: "arrow.down.right.and.arrow.up.left")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white)
                    .frame(width: 34, height: 34)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("退出全屏")
        }
        .padding(.horizontal, 20)
        .padding(.top, 16)
        .padding(.bottom, 12)
        .background(
            LinearGradient(
                colors: [.clear, .black.opacity(0.82)],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea(edges: .bottom)
        )
    }

    private var transcriptDrawer: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text("讲解文字稿")
                    .font(.headline)
                    .foregroundStyle(.white)
                Spacer()
                Button {
                    withAnimation(.easeOut(duration: 0.2)) {
                        showTranscriptDrawer = false
                    }
                    scheduleAutoHide()
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.title3)
                        .foregroundStyle(.white.opacity(0.7))
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)

            Divider().overlay(.white.opacity(0.15))

            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 6) {
                        ForEach(Array(film.timing.lines.enumerated()), id: \.element.id) { idx, line in
                            let active = idx == activeLineIndex
                            Button {
                                controller.seek(to: line.start)
                                if !controller.isPlaying { controller.togglePlay() }
                            } label: {
                                HStack(alignment: .top, spacing: 10) {
                                    Text(NativeFilmPlayerView.clockString(line.start))
                                        .font(.caption.monospacedDigit())
                                        .foregroundStyle(active ? LabTheme.Trace.voltage : .white.opacity(0.5))
                                        .frame(width: 38, alignment: .leading)
                                    Text(line.text)
                                        .font(.subheadline)
                                        .foregroundStyle(active ? .white : .white.opacity(0.75))
                                        .fontWeight(active ? .semibold : .regular)
                                        .multilineTextAlignment(.leading)
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 9)
                                .background(active ? .white.opacity(0.12) : .clear)
                                .clipShape(RoundedRectangle(cornerRadius: 8))
                            }
                            .buttonStyle(.plain)
                            .id(line.id)
                        }
                    }
                    .padding(12)
                }
                .onChange(of: activeLineIndex) { _, newIdx in
                    if film.timing.lines.indices.contains(newIdx) {
                        withAnimation(.easeOut(duration: 0.2)) {
                            proxy.scrollTo(film.timing.lines[newIdx].id, anchor: .center)
                        }
                    }
                }
            }
        }
        .frame(width: 310)
        .frame(maxHeight: .infinity)
        .background(.ultraThinMaterial)
        .background(Color.black.opacity(0.72))
    }

    private func scheduleAutoHide() {
        hideTask?.cancel()
        guard controller.isPlaying && !controller.isScrubbing && !showTranscriptDrawer else {
            if !showControls {
                withAnimation(.easeInOut(duration: 0.2)) {
                    showControls = true
                }
            }
            return
        }
        hideTask = Task {
            try? await Task.sleep(for: .seconds(3.5))
            guard !Task.isCancelled else { return }
            await MainActor.run {
                if controller.isPlaying && !controller.isScrubbing && !showTranscriptDrawer {
                    withAnimation(.easeInOut(duration: 0.25)) {
                        showControls = false
                    }
                }
            }
        }
    }
}
