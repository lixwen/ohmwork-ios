import Combine
import SwiftUI

/// CC/CV charging of a lithium-ion cell: voltage and current against time, with a cursor that replays one charge.
/// Mirrors `ohmwork/src/widgets/power/ChargeLab.tsx`.
struct ChargeLab: View {
    /// The cell being charged: 2000 mAh.
    private static let capacity: Double = 2
    /// Effective series resistance while charging (ohmic plus polarisation), in ohms.
    private static let rCharge: Double = 0.15
    /// The charger stops when the current has fallen to this fraction of the set current.
    private static let termination: Double = 0.1
    private static let stepsPerHour: Int = 240
    private static let hours: Double = 5
    private static let steps: Int = Int(hours) * stepsPerHour
    /// Seconds the cursor takes to run along the curve, and how long it rests at the end.
    private static let sweep: Double = 10
    private static let hold: Double = 2

    private struct Charge {
        /// [hours, volts] and [hours, amps], one sample every 15 s
        let voltage: [(Double, Double)]
        let current: [(Double, Double)]
        let soc: [Double]
        /// Sample at which constant voltage takes over, and at which charging stops.
        let kCv: Int
        let kDone: Int
    }

    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    @State private var iSet: Double = 1
    @State private var playing: Bool = true
    @State private var time: Double = 0
    @State private var lastTick: Date? = nil

    private let ticker = Timer.publish(every: 1.0 / 60.0, on: .main, in: .common).autoconnect()

    /// Constant current until the terminal voltage (open-circuit voltage + I × r)
    /// reaches 4.2 V, then constant voltage: the current is whatever 4.2 V can
    /// still push through r, and it decays as the cell fills. Stops at 1/10 of the
    /// set current, after which the cell rests at its open-circuit voltage.
    private static func charge(iSet: Double) -> Charge {
        let dt = 1.0 / Double(stepsPerHour)
        var voltage: [(Double, Double)] = []
        var current: [(Double, Double)] = []
        var socs: [Double] = []
        voltage.reserveCapacity(steps + 1)
        current.reserveCapacity(steps + 1)
        socs.reserveCapacity(steps + 1)

        var soc = 0.0
        var kCv = -1
        var kDone = -1
        for k in 0...steps {
            let ocv = BatteryModel.openCircuitVoltage(soc)
            var i = 0.0
            var v = ocv
            if kDone < 0 {
                i = iSet
                v = ocv + iSet * rCharge
                if v >= BatteryModel.vFull {
                    v = BatteryModel.vFull
                    i = (BatteryModel.vFull - ocv) / rCharge
                    if kCv < 0 { kCv = k }
                }
                if kCv >= 0 && i <= iSet * termination {
                    kDone = k
                    i = 0.0
                    v = ocv
                }
            }
            voltage.append((Double(k) * dt, v))
            current.append((Double(k) * dt, i))
            socs.append(soc)
            soc = min(1.0, soc + (i * dt) / capacity)
        }
        // both always happen inside the window for the slider's range; this only keeps the indices valid
        if kCv < 0 { kCv = steps }
        if kDone < 0 { kDone = steps }
        return Charge(voltage: voltage, current: current, soc: socs, kCv: kCv, kDone: kDone)
    }

    var body: some View {
        let sim = Self.charge(iSet: iSet)
        let dt = 1.0 / Double(Self.stepsPerHour)
        let tCv = Double(sim.kCv) * dt
        let tDone = Double(sim.kDone) * dt
        let socCv = sim.soc[sim.kCv]
        let socEnd = sim.soc[sim.kDone]
        let cRate = iSet / Self.capacity

        // the cursor runs from empty to a little past "full", rests, and starts over
        let kEnd = min(Self.steps, sim.kDone + Self.stepsPerHour / 4)
        let cyclePos = time.truncatingRemainder(dividingBy: Self.sweep + Self.hold)
        let k = min(Self.steps, max(0, Int((min(1.0, cyclePos / Self.sweep) * Double(kEnd)).rounded())))
        let tNow = Double(k) * dt
        let vNow = sim.voltage[k].1
        let iNow = sim.current[k].1
        let socNow = sim.soc[k]
        let stage = k < sim.kCv ? "恒流充电" : (k < sim.kDone ? "恒压充电" : "已充满")

        let tone: LabNoteTone
        let note: String
        if cRate > 1 {
            tone = .warn
            note = "\(SIFormat.sig(cRate, digits: 2))C 充电，超过了大多数锂电池允许的 1C。电量才到 \(SIFormat.percent(socCv))，电压就顶到了 4.2 V；电池发热大、老化快，低温下还可能析出金属锂，有安全风险。"
        } else if cRate > 0.5 {
            tone = .neutral
            note = "\(SIFormat.sig(cRate, digits: 2))C 充电：电量到 \(SIFormat.percent(socCv)) 时电压就碰到 4.2 V，剩下的只能靠恒压阶段慢慢补。和 0.5C 相比电流大了，总时间却没有按比例缩短。"
        } else {
            tone = .good
            note = "\(SIFormat.sig(cRate, digits: 2))C 充电，比较温和：恒流阶段就能充到 \(SIFormat.percent(socCv))，电池发热小，对寿命友好。"
        }

        // Battery gauge (110 × 190): body 25–85 × 22–146, inner fill area 31–79 × 28–140, texts below.
        let schematic = SchematicCanvas(width: 110, height: 190) {
            SchematicElement.box(x: 43, y: 12, w: 24, h: 10, cornerRadius: 2, fill: nil, stroke: LabTheme.foreground, lineWidth: 1.75)
            SchematicElement.box(x: 25, y: 22, w: 60, h: 124, cornerRadius: 8, fill: nil, stroke: LabTheme.foreground, lineWidth: 1.75)
            SchematicElement.box(x: 31, y: 140 - 112 * socNow, w: 48, h: 112 * socNow, cornerRadius: 3, fill: LabTheme.Trace.good, stroke: nil)
            SchematicElement.label(x: 55, y: 166, text: SIFormat.percent(socNow), bold: true)
            SchematicElement.label(x: 55, y: 184, text: stage, muted: true)
        }
        .accessibilityLabel("电池电量 \(SIFormat.percent(socNow))，\(stage)")

        let plots = VStack(spacing: 8) {
            LabPlotView(
                x: PlotAxis(min: 0, max: Self.hours),
                y: PlotAxis(min: 2.8, max: 4.6, label: "电池端电压 (V)", format: { SIFormat.fixed($0, decimals: 2) }),
                series: [
                    PlotSeries(points: sim.voltage, label: "端电压", color: LabTheme.Trace.voltage),
                    PlotSeries(points: [(0, BatteryModel.vFull), (Self.hours, BatteryModel.vFull)], label: "充电上限 4.2 V", color: LabTheme.Trace.ref, dashed: true, width: 1.5),
                ],
                markers: [
                    PlotMarker(x: tNow, y: vNow, label: "\(SIFormat.fixed(vNow, decimals: 2)) V", color: LabTheme.Trace.voltage)
                ],
                lines: [
                    PlotRefLine(x: tCv),
                    PlotRefLine(x: tNow),
                ],
                height: 160
            )
            LabPlotView(
                x: PlotAxis(min: 0, max: Self.hours, label: "时间 (h)"),
                y: PlotAxis(min: 0, max: 4, label: "充电电流 (A)"),
                series: [
                    PlotSeries(points: sim.current, label: "充电电流", color: LabTheme.Trace.current)
                ],
                markers: [
                    PlotMarker(x: tDone, y: 0, label: "充满，停止"),
                    PlotMarker(x: tNow, y: iNow, label: SIFormat.formatSI(iNow, unit: "A"), color: LabTheme.Trace.current),
                ],
                lines: [
                    PlotRefLine(x: tCv, label: "转入恒压"),
                    PlotRefLine(x: tNow),
                ],
                height: 170
            )
        }

        return LabCard(
            title: "锂电池的恒流恒压充电",
            hint: "一节 2000 mAh 的锂电池从放空充到满。调充电电流，看恒流和恒压两个阶段各占多久。",
            onReset: {
                iSet = 1
            },
            isPlaying: playing,
            onTogglePlay: {
                playing.toggle()
                lastTick = nil
            }
        ) {
            LabStage {
                if horizontalSizeClass == .regular {
                    HStack(alignment: .center, spacing: 20) {
                        schematic
                            .frame(maxWidth: 130)
                        plots
                    }
                } else {
                    VStack(spacing: 14) {
                        schematic
                        plots
                    }
                }
            }

            LabControls {
                LabSlider(
                    label: "充电电流",
                    value: $iSet,
                    min: 0.5,
                    max: 3,
                    step: 0.1,
                    format: { v in
                        "\(SIFormat.formatSI(v, unit: "A"))（\(SIFormat.sig(v / Self.capacity, digits: 2))C）"
                    },
                    color: LabTheme.Trace.current
                )
            }

            LabReadouts {
                LabReadout(
                    label: "恒流阶段",
                    value: BatteryModel.formatHours(tCv),
                    sub: "充到 \(SIFormat.percent(socCv))"
                )
                LabReadout(
                    label: "恒压阶段",
                    value: BatteryModel.formatHours(tDone - tCv),
                    sub: "再补 \(SIFormat.percent(socEnd - socCv))"
                )
                LabReadout(label: "总充电时间", value: BatteryModel.formatHours(tDone))
                LabReadout(
                    label: "截止电流",
                    value: SIFormat.formatSI(iSet * Self.termination, unit: "A"),
                    sub: "设定电流的 1/10"
                )
            }

            LabNote(tone: tone, text: note)
        }
        .onReceive(ticker) { now in
            guard playing else {
                lastTick = nil
                return
            }
            guard let prev = lastTick else {
                lastTick = now
                return
            }
            let delta = min(0.05, max(0.0, now.timeIntervalSince(prev)))
            lastTick = now
            time += delta
        }
    }
}
