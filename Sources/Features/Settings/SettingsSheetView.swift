import SwiftUI

struct SettingsSheetView: View {
    @Environment(AppSettings.self) private var settings
    @Environment(ProgressStore.self) private var progress
    @Environment(\.dismiss) private var dismiss

    @State private var confirmReset = false

    private let repo = ContentRepository.shared

    var body: some View {
        @Bindable var settings = settings
        NavigationStack {
            Form {
                Section("外观") {
                    Picker("颜色主题", selection: $settings.appearance) {
                        ForEach(AppAppearance.allCases) { mode in
                            Text(mode.title).tag(mode)
                        }
                    }
                }

                Section("交互与播放") {
                    Toggle("触觉反馈", isOn: $settings.hapticsEnabled)
                    Toggle("讲解默认显示字幕", isOn: $settings.captionsEnabled)
                }

                Section("学习进度") {
                    HStack {
                        Text("已完成课程")
                        Spacer()
                        Text("\(progress.completedKeys.count) / \(repo.lessons.count)")
                            .monospacedDigit()
                            .foregroundStyle(LabTheme.mutedForeground)
                    }
                    Button("重置学习进度", role: .destructive) {
                        confirmReset = true
                    }
                }

                Section("关于 Ohmwork") {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Ohmwork 交互式电子电路学堂")
                            .font(.subheadline.weight(.semibold))
                        Text("100% 原生 SwiftUI 重写版本，基于开源项目 linjiejim/ohmwork（MIT License）。课程文字、公式、交互实验及语音讲解均打包于本地，可完全离线学习。")
                            .font(.caption)
                            .foregroundStyle(LabTheme.mutedForeground)
                    }
                    .padding(.vertical, 4)
                }
            }
            .navigationTitle("设置")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("完成") { dismiss() }
                }
            }
            .confirmationDialog("确定要重置所有学习进度吗？", isPresented: $confirmReset, titleVisibility: .visible) {
                Button("全部清除", role: .destructive) {
                    progress.resetAll()
                }
                Button("取消", role: .cancel) {}
            }
        }
    }
}
