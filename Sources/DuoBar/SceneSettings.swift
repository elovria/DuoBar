import SwiftUI

/// 场景管理放在设置中。面板仅保留日常使用的切换和撤销。
struct SceneSettingsPage: View {
    @Bindable var model: AppModel
    @State private var newName = ""
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var canSave: Bool { model.sceneBook.canSave(newName) }

    var body: some View {
        Section {
            ForEach(model.sceneBook.scenes) { scene in
                sceneRow(scene)
            }
            HStack {
                TextField(tr("另存当前布局"), text: $newName, prompt: Text(tr("新场景名称")))
                    .onSubmit(save)
                Button(tr("另存为场景"), action: save)
                    .disabled(!canSave)
            }
            if !newName.isEmpty && !canSave {
                Text(tr("请输入不重复的名称，最多 12 个字。"))
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
        } header: {
            HStack {
                Text(tr("场景布局"))
                Spacer()
                if model.previousScenes != nil {
                    Button(tr("撤销上一步")) { animate { model.undoScene() } }
                        .buttonStyle(.link)
                }
            }
        } footer: {
            SectionNote(tr("图标、状态和指示灯页的调整会自动保存到当前场景。另存一份再编辑，即可保留原布局。"))
        }

        Section {
            Toggle(tr("麦克风使用时切换到会议"), isOn: $model.meetingOnMic)
            Toggle(tr("连接外接显示器时切换到开发"), isOn: $model.developOnDisplay)
        } header: {
            Text(tr("自动切换"))
        } footer: {
            SectionNote(tr("会议优先。面板和设置关闭后再切换，条件结束时回到手选场景。手选后，在触发条件改变前保持你的选择。"))
        }

        Section {
            Toggle(tr("按住 Option 临时查看"), isOn: $model.enablePeek)
            if model.enablePeek {
                Picker(tr("临时显示"), selection: Binding(
                    get: { model.sceneBook.scene(model.peekSceneID)?.id ?? "" },
                    set: { model.peekSceneID = $0 }
                )) {
                    Text(tr("CPU · 网速 · 内存")).tag("")
                    Divider()
                    ForEach(model.sceneBook.scenes) { scene in
                        Text(scene.displayName).tag(scene.id)
                    }
                }
            }
        } footer: {
            SectionNote(tr("指向菜单栏图标或打开面板，按住 ⌥ 查看另一套读数，松开即可恢复。"))
        }

        Section {
            Toggle(tr("保留最近三次状态变化"), isOn: $model.recordChanges)
            if model.recordChanges && !model.recent.entries.isEmpty {
                Button(tr("清空最近变化")) { model.clearRecentChanges() }
            }
        } footer: {
            SectionNote(tr("只在本次运行中保留。跟踪网络、电源、VPN 和音频等状态，不保存网络或设备名称。关闭后清空。"))
        }
    }

    private func sceneRow(_ scene: LayoutScene) -> some View {
        let current = model.sceneBook.current.id == scene.id
        return HStack(spacing: 10) {
            Button {
                animate { model.chooseScene(scene.id) }
            } label: {
                HStack(spacing: 10) {
                    IconBadge(symbol: scene.symbol, color: scene.color, size: 28)
                    RowLabel(title: scene.displayName, detail: scene.layout.summary)
                    Spacer(minLength: 4)
                    if current {
                        if model.sceneBook.automatic {
                            Text(tr("自动")).foregroundStyle(.secondary).font(.caption)
                        }
                        Image(systemName: "checkmark").foregroundStyle(Color.accentColor)
                            .fontWeight(.semibold)
                    }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityValue(current ? tr("已选择") : tr("未选择"))
            .help(tr("切换到\(scene.displayName)"))
            Menu {
                Button(tr("编辑图标…")) {
                    model.chooseScene(scene.id)
                    model.openSettings(page: .icon)
                }
                if let preset = scene.preset {
                    Button(tr("恢复预设布局")) { animate { model.restoreScene(scene.id) } }
                        .disabled(preset.layout == scene.layout)
                } else {
                    Button(tr("删除场景"), role: .destructive) { animate { model.removeScene(scene.id) } }
                }
            } label: {
                Image(systemName: "ellipsis.circle")
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .fixedSize()
            .accessibilityLabel(tr("\(scene.displayName)的更多选项"))
        }
    }

    private func save() {
        guard canSave else { return }
        animate { model.saveScene(as: newName) }
        newName = ""
    }

    private func animate(_ operation: () -> Void) {
        withAnimation(reduceMotion ? nil : .snappy(duration: 0.2), operation)
    }
}

extension LayoutScene {
    var color: Color {
        switch id {
        case Self.daily.id: .orange
        case Self.meeting.id: .blue
        case Self.development.id: .indigo
        default: .teal
        }
    }
}
