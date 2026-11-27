import SwiftUI

enum LabNoteTone {
    case neutral, good, warn, bad

    var color: Color {
        switch self {
        case .neutral: return LabTheme.mutedForeground
        case .good: return LabTheme.success
        case .warn: return LabTheme.warning
        case .bad: return LabTheme.destructive
        }
    }
}

/// Hairline-bordered flat experiment card matching `src/lab/Lab.tsx`.
struct LabCard<Content: View>: View {
    let title: String
    var hint: String? = nil
    var onReset: (() -> Void)? = nil
    var isPlaying: Bool? = nil
    var onTogglePlay: (() -> Void)? = nil
    @ViewBuilder var content: () -> Content

    @State private var resetTick = 0

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) {
                Image(systemName: "flask")
                    .font(.subheadline)
                    .foregroundStyle(LabTheme.faintForeground)
                Text(title)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(LabTheme.foreground)
                    .lineLimit(1)
                Spacer()
                if let isPlaying, let onTogglePlay {
                    Button {
                        onTogglePlay()
                    } label: {
                        Image(systemName: isPlaying ? "pause.fill" : "play.fill")
                            .font(.subheadline)
                            .frame(width: 30, height: 30)
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(LabTheme.mutedForeground)
                    .accessibilityLabel(isPlaying ? "暂停" : "播放")
                }
                if let onReset {
                    Button {
                        resetTick += 1
                        onReset()
                    } label: {
                        Image(systemName: "arrow.counterclockwise")
                            .font(.subheadline)
                            .frame(width: 30, height: 30)
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(LabTheme.mutedForeground)
                    .sensoryFeedback(.impact(flexibility: .soft, intensity: 0.6), trigger: resetTick)
                    .accessibilityLabel("恢复初始值")
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 8)

            if let hint, !hint.isEmpty {
                Divider().overlay(LabTheme.border)
                Text(hint)
                    .font(.footnote)
                    .foregroundStyle(LabTheme.mutedForeground)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
            }

            content()
        }
        .background(LabTheme.card)
        .clipShape(RoundedRectangle(cornerRadius: LabTheme.cornerRadius))
        .overlay(
            RoundedRectangle(cornerRadius: LabTheme.cornerRadius)
                .stroke(LabTheme.border, lineWidth: 1)
        )
    }
}

struct LabStage<Content: View>: View {
    var plain: Bool = false
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Divider().overlay(LabTheme.border)
            content()
                .frame(maxWidth: .infinity)
                .padding(14)
                .background(plain ? LabTheme.background : LabTheme.sunken)
        }
    }
}

struct LabControls<Content: View>: View {
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Divider().overlay(LabTheme.border)
            VStack(alignment: .leading, spacing: 12) {
                content()
            }
            .padding(14)
        }
    }
}

struct LabReadouts<Content: View>: View {
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Divider().overlay(LabTheme.border)
            LazyVGrid(
                columns: [GridItem(.adaptive(minimum: 110, maximum: 220), alignment: .topLeading)],
                alignment: .leading,
                spacing: 12
            ) {
                content()
            }
            .padding(14)
        }
    }
}

struct LabReadout: View {
    let label: String
    let value: String
    var color: Color? = nil
    var sub: String? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 5) {
                if let color {
                    Circle()
                        .fill(color)
                        .frame(width: 7, height: 7)
                }
                Text(label)
                    .font(.caption)
                    .foregroundStyle(LabTheme.faintForeground)
            }
            Text(value)
                .font(.headline.monospacedDigit())
                .foregroundStyle(LabTheme.foreground)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            if let sub {
                Text(sub)
                    .font(.caption2)
                    .foregroundStyle(LabTheme.mutedForeground)
            }
        }
    }
}

struct LabNote: View {
    var tone: LabNoteTone = .neutral
    let text: String

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Divider().overlay(LabTheme.border)
            Text(text)
                .font(.footnote)
                .foregroundStyle(tone.color)
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

/// Interactive slider supporting linear, logarithmic, and E12/E24 snapping.
struct LabSlider: View {
    let label: String
    @Binding var value: Double
    let min: Double
    let max: Double
    var step: Double? = nil
    var unit: String? = nil
    var format: ((Double) -> String)? = nil
    var log: Bool = false
    var snap: CircuitMath.ESeries? = nil
    var color: Color? = nil
    var disabled: Bool = false

    private let stepsCount: Double = 1000.0

    private var sliderBinding: Binding<Double> {
        Binding(
            get: {
                if log {
                    let safeMin = Swift.max(1e-18, min)
                    let safeMax = Swift.max(safeMin * 1.0001, max)
                    let clamped = CircuitMath.clamp(value, min: safeMin, max: safeMax)
                    return (Foundation.log(clamped / safeMin) / Foundation.log(safeMax / safeMin)) * stepsCount
                }
                return CircuitMath.clamp(value, min: min, max: max)
            },
            set: { pos in
                if log {
                    let safeMin = Swift.max(1e-18, min)
                    let safeMax = Swift.max(safeMin * 1.0001, max)
                    let raw = safeMin * pow(safeMax / safeMin, pos / stepsCount)
                    value = snap.map { CircuitMath.nearestE(raw, series: $0) } ?? raw
                } else {
                    value = snap.map { CircuitMath.nearestE(pos, series: $0) } ?? pos
                }
            }
        )
    }

    var body: some View {
        let displayText = format?(value) ?? SIFormat.formatValue(value, unit: unit)
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                if let color {
                    Circle()
                        .fill(color)
                        .frame(width: 7, height: 7)
                }
                Text(label)
                    .font(.subheadline)
                    .foregroundStyle(LabTheme.foreground)
                Spacer()
                Text(displayText)
                    .font(.subheadline.monospacedDigit().weight(.medium))
                    .foregroundStyle(LabTheme.foreground)
            }
            if log {
                Slider(value: sliderBinding, in: 0...stepsCount)
                    .tint(color ?? LabTheme.primary)
                    .disabled(disabled)
            } else if let step {
                Slider(value: sliderBinding, in: min...max, step: step)
                    .tint(color ?? LabTheme.primary)
                    .disabled(disabled)
            } else {
                Slider(value: sliderBinding, in: min...max)
                    .tint(color ?? LabTheme.primary)
                    .disabled(disabled)
            }
        }
    }
}

struct LabSegmented<T: Hashable>: View {
    let label: String?
    @Binding var selection: T
    let options: [(value: T, label: String)]

    init(_ label: String? = nil, selection: Binding<T>, options: [(T, String)]) {
        self.label = label
        self._selection = selection
        self.options = options
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if let label {
                Text(label)
                    .font(.caption)
                    .foregroundStyle(LabTheme.mutedForeground)
            }
            Picker(label ?? "选择", selection: $selection) {
                ForEach(options, id: \.value) { opt in
                    Text(opt.label).tag(opt.value)
                }
            }
            .pickerStyle(.segmented)
        }
    }
}

struct LabToggle: View {
    let label: String
    @Binding var isOn: Bool
    var color: Color? = nil

    var body: some View {
        Toggle(isOn: $isOn) {
            HStack(spacing: 6) {
                if let color {
                    Circle().fill(color).frame(width: 7, height: 7)
                }
                Text(label)
                    .font(.subheadline)
                    .foregroundStyle(LabTheme.foreground)
            }
        }
        .tint(color ?? LabTheme.primary)
    }
}
