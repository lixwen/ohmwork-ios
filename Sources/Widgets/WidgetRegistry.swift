import SwiftUI

/// Central registry mapping all 96 Ohmwork widget names to pure native SwiftUI views via O(1) factory lookup.
enum WidgetRegistry {
    static let supportedWidgetNames: Set<String> = Set(factories.keys)

    private static let factories: [String: ([String: JSONValue]) -> AnyView] = [
        // Basics (7)
        "WaterCircuitLab": { _ in AnyView(WaterCircuitLab()) },
        "OhmsLawLab": { props in
            let isCompact: Bool = {
                if case .bool(let b) = props["compact"] { return b }
                return false
            }()
            return AnyView(OhmsLawLab(compact: isCompact))
        },
        "PowerLab": { _ in AnyView(PowerLab()) },
        "BatteryLifeLab": { _ in AnyView(BatteryLifeLab()) },
        "SeriesParallelLab": { _ in AnyView(SeriesParallelLab()) },
        "VoltageDividerLab": { _ in AnyView(VoltageDividerLab()) },
        "KclNodeLab": { _ in AnyView(KclNodeLab()) },

        // Components (7)
        "ColorCodeLab": { props in
            let keepAs: String? = {
                if case .string(let s) = props["keepAs"] { return s }
                return nil
            }()
            return AnyView(ColorCodeLab(keepAs: keepAs))
        },
        "SmdCodeLab": { _ in AnyView(SmdCodeLab()) },
        "RcChargeLab": { _ in AnyView(RcChargeLab()) },
        "InductorKickLab": { _ in AnyView(InductorKickLab()) },
        "RelayLab": { _ in AnyView(RelayLab()) },
        "RelayDriverFigure": { _ in AnyView(RelayDriverFigure()) },
        "FuseLab": { _ in AnyView(FuseLab()) },

        // ACSignals (9)
        "WaveformLab": { _ in AnyView(WaveformLab()) },
        "ReactanceLab": { _ in AnyView(ReactanceLab()) },
        "ImpedancePhaseLab": { _ in AnyView(ImpedancePhaseLab()) },
        "RcFilterLab": { _ in AnyView(RcFilterLab()) },
        "ResonanceLab": { _ in AnyView(ResonanceLab()) },
        "DecibelLab": { _ in AnyView(DecibelLab()) },
        "FourierLab": { _ in AnyView(FourierLab()) },
        "PhaseShiftLab": { _ in AnyView(PhaseShiftLab()) },
        "RingingLab": { _ in AnyView(RingingLab()) },

        // Semiconductors (7)
        "DiodeCurveLab": { _ in AnyView(DiodeCurveLab()) },
        "LedResistorLab": { _ in AnyView(LedResistorLab()) },
        "ZenerLab": { _ in AnyView(ZenerLab()) },
        "BjtSwitchLab": { _ in AnyView(BjtSwitchLab()) },
        "MosfetSwitchLab": { _ in AnyView(MosfetSwitchLab()) },
        "MosfetGateFigure": { _ in AnyView(MosfetGateFigure()) },
        "SwitchSidesFigure": { _ in AnyView(SwitchSidesFigure()) },

        // Analog (8)
        "CommonEmitterLab": { _ in AnyView(CommonEmitterLab()) },
        "OpampGainLab": { _ in AnyView(OpampGainLab()) },
        "FollowerLab": { _ in AnyView(FollowerLab()) },
        "ComparatorLab": { _ in AnyView(ComparatorLab()) },
        "SchmittLab": { _ in AnyView(SchmittLab()) },
        "GainBandwidthLab": { _ in AnyView(GainBandwidthLab()) },
        "Timer555Lab": { _ in AnyView(Timer555Lab()) },
        "Timer555Inside": { _ in AnyView(Timer555Inside()) },

        // Power (5)
        "RectifierLab": { _ in AnyView(RectifierLab()) },
        "LdoLab": { _ in AnyView(LdoLab()) },
        "BuckBoostLab": { _ in AnyView(BuckBoostLab()) },
        "BatteryLab": { _ in AnyView(BatteryLab()) },
        "ChargeLab": { _ in AnyView(ChargeLab()) },

        // Digital (8)
        "LogicLevelLab": { _ in AnyView(LogicLevelLab()) },
        "LogicGateLab": { _ in AnyView(LogicGateLab()) },
        "BinaryAdderLab": { _ in AnyView(BinaryAdderLab()) },
        "DFlipFlopLab": { _ in AnyView(DFlipFlopLab()) },
        "CounterShiftLab": { _ in AnyView(CounterShiftLab()) },
        "PwmLab": { _ in AnyView(PwmLab()) },
        "AdcLab": { _ in AnyView(AdcLab()) },
        "SevenSegLab": { _ in AnyView(SevenSegLab()) },

        // MCU (11)
        "PullResistorLab": { _ in AnyView(PullResistorLab()) },
        "OutputStageLab": { _ in AnyView(OutputStageLab()) },
        "DebounceLab": { _ in AnyView(DebounceLab()) },
        "UartWiringFigure": { _ in AnyView(UartWiringFigure()) },
        "UartFrameLab": { _ in AnyView(UartFrameLab()) },
        "I2cBusFigure": { _ in AnyView(I2cBusFigure()) },
        "I2cFrameLab": { _ in AnyView(I2cFrameLab()) },
        "I2cPullupLab": { _ in AnyView(I2cPullupLab()) },
        "SpiBusFigure": { _ in AnyView(SpiBusFigure()) },
        "SpiLab": { _ in AnyView(SpiLab()) },
        "DifferentialLab": { _ in AnyView(DifferentialLab()) },

        // Sensors (8)
        "SensorChainLab": { _ in AnyView(SensorChainLab()) },
        "NtcLab": { _ in AnyView(NtcLab()) },
        "LdrLab": { _ in AnyView(LdrLab()) },
        "WheatstoneLab": { _ in AnyView(WheatstoneLab()) },
        "UltrasonicLab": { _ in AnyView(UltrasonicLab()) },
        "TiltLab": { _ in AnyView(TiltLab()) },
        "EncoderLab": { _ in AnyView(EncoderLab()) },
        "AveragingLab": { _ in AnyView(AveragingLab()) },

        // RF (7)
        "WavelengthLab": { _ in AnyView(WavelengthLab()) },
        "AntennaLengthLab": { _ in AnyView(AntennaLengthLab()) },
        "DipolePatternLab": { _ in AnyView(DipolePatternLab()) },
        "ModulationLab": { _ in AnyView(ModulationLab()) },
        "ConstellationLab": { _ in AnyView(ConstellationLab()) },
        "LinkBudgetLab": { _ in AnyView(LinkBudgetLab()) },
        "ReflectionLab": { _ in AnyView(ReflectionLab()) },

        // Schematics (10)
        "SymbolStylesFigure": { _ in AnyView(SymbolStylesFigure()) },
        "SymbolVariantsFigure": { _ in AnyView(SymbolVariantsFigure()) },
        "SymbolQuizLab": { _ in AnyView(SymbolQuizLab()) },
        "NetLabelFigure": { _ in AnyView(NetLabelFigure()) },
        "PowerGroundFigure": { _ in AnyView(PowerGroundFigure()) },
        "BlockExplorerLab": { _ in AnyView(BlockExplorerLab()) },
        "SchematicWalkLab": { _ in AnyView(SchematicWalkLab()) },
        "DecouplingLab": { _ in AnyView(DecouplingLab()) },
        "DatasheetCheckLab": { _ in AnyView(DatasheetCheckLab()) },
        "DeratingFigure": { _ in AnyView(DeratingFigure()) },

        // Design (9)
        "DesignFlowLab": { _ in AnyView(DesignFlowLab()) },
        "PowerBudgetLab": { _ in AnyView(PowerBudgetLab()) },
        "LoggerBlockDiagram": { _ in AnyView(LoggerBlockDiagram()) },
        "StackupLab": { _ in AnyView(StackupLab()) },
        "TraceWidthLab": { _ in AnyView(TraceWidthLab()) },
        "ReturnPathLab": { _ in AnyView(ReturnPathLab()) },
        "LoopInductanceLab": { _ in AnyView(LoopInductanceLab()) },
        "MultimeterLab": { _ in AnyView(MultimeterLab()) },
        "ScopeLab": { _ in AnyView(ScopeLab()) },
    ]

    static func view(for name: String, props: [String: JSONValue]) -> AnyView {
        if let factory = factories[name] {
            return factory(props)
        }
        return AnyView(
            LabCard(title: name) {
                LabNote(tone: .warn, text: "未注册的实验组件：\(name)")
            }
        )
    }
}
