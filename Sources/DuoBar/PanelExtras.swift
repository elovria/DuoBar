import SwiftUI

enum PanelExtra: String { case scenes, recent }

/// 各场景实用的入口，保留在同一个面板内，切换后立即看到上方的新读数。
struct ScenePickerPanel: View {
    let model: AppModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(spacing: 0) {
            MenuTitleRow(title: tr("切换场景")) {
                if model.previousScenes != nil {
                    Button(tr("撤销")) { change { model.undoScene() } }
                        .buttonStyle(.link).font(.callout)
                }
            }
            let maxHeight = min(230, max(90, model.panelHeightLimit - 456))
            if CGFloat(model.sceneBook.scenes.count) * 40 > maxHeight {
                ScrollView { rows }
                    .frame(height: maxHeight)
                    .scrollBounceBehavior(.basedOnSize)
            } else {
                rows
            }
            MenuDivider()
            MenuItem(title: tr("管理场景…")) { model.openSettings(page: .scenes) }
        }
    }

    private var rows: some View {
        VStack(spacing: 4) {
            ForEach(model.sceneBook.scenes) { scene in
                let active = model.sceneBook.current.id == scene.id
                MenuRow(title: scene.displayName, subtitle: scene.layout.summary, emphasized: active,
                        help: tr("切换到\(scene.displayName)"), action: { change { model.chooseScene(scene.id) } }) {
                    IconBadge(symbol: scene.symbol, color: scene.color, size: 24)
                } trailing: {
                    if active {
                        if model.sceneBook.automatic {
                            Text(tr("自动")).font(.caption).foregroundStyle(.secondary)
                        }
                        Image(systemName: "checkmark")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(Color.accentColor)
                    }
                }
                .accessibilityValue(active ? tr("已选择") : tr("未选择"))
            }
        }
    }

    private func change(_ operation: () -> Void) {
        withAnimation(reduceMotion ? nil : .snappy(duration: 0.22, extraBounce: 0.02), operation)
    }
}

struct RecentChangesPanel: View {
    let model: AppModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(spacing: 2) {
            MenuTitleRow(title: tr("最近变化")) {
                if !model.recent.entries.isEmpty {
                    Button(tr("清空")) { model.clearRecentChanges() }
                        .buttonStyle(.link).font(.callout)
                }
            }
            if !model.recordChanges {
                MenuNote(text: tr("状态记录已关闭。"))
                MenuItem(title: tr("开启最近变化")) { model.recordChanges = true }
            } else if model.recent.entries.isEmpty {
                MenuNote(text: tr("暂时没有变化。网络、电源或音频等状态变化后，这里会显示最近三次记录。"))
                    .padding(.bottom, 8)
            } else {
                ForEach(model.recent.entries) { entry in
                    HStack(spacing: 8) {
                        let kind = entry.change.indicator
                        IndicatorIcon(kind: kind, size: 14)
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(kind.tint?.color ?? Color.accentColor)
                            .frame(width: 18)
                            .accessibilityHidden(true)
                        Text(entry.change.title)
                            .font(.system(size: 12))
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 2)
                        Text(entry.date, format: .dateTime.hour(.twoDigits(amPM: .omitted)).minute().second())
                            .font(.system(size: 11)).monospacedDigit()
                            .foregroundStyle(.secondary).fixedSize()
                    }
                    .padding(.horizontal, MenuMetrics.inset)
                    .frame(minHeight: 28)
                    .accessibilityElement(children: .combine)
                    .transition(reduceMotion ? .opacity : .opacity.combined(with: .offset(y: -4)))
                }
                MenuDivider()
                MenuNote(text: tr("仅保留到退出 DuoBar。")).padding(.bottom, 4)
            }
        }
        .animation(reduceMotion ? nil : .easeOut(duration: 0.16), value: model.recent.entries)
    }
}

/// 按住 Option 时在原位置显示数字，松开恢复原内容，不推动底部按钮。
struct PeekReadings: View {
    let model: AppModel

    var body: some View {
        GeometryReader { box in
            let spacious = box.size.height > 95
            VStack(spacing: spacious ? 12 : 0) {
                if box.size.height > 130 {
                    HStack {
                        Label(tr("临时查看"), systemImage: "option")
                            .font(.system(size: 12, weight: .medium))
                        Spacer()
                        Text(tr("松开恢复"))
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                    }
                    .padding(.horizontal, 10)
                }
                readings(spacious: spacious)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .padding(.horizontal, 6)
        .panelCard()
    }

    private func readings(spacious: Bool) -> some View {
        HStack(spacing: 0) {
            ForEach(Slot.allCases.filter { model.peekLayout[$0] != nil }) { slot in
                if let kind = model.peekLayout.metric(at: slot) {
                    let value = model.reading(kind)
                    VStack(spacing: spacious ? 6 : 3) {
                        if spacious {
                            ZStack {
                                Circle().stroke(Color.primary.opacity(0.13), lineWidth: 3.5)
                                Circle().trim(from: 0, to: min(1, max(0, value.level)))
                                    .stroke(gaugeColor(slot), style: StrokeStyle(lineWidth: 3.5, lineCap: .round))
                                    .rotationEffect(.degrees(-90))
                                Image(systemName: kind.symbol)
                                    .font(.system(size: 16, weight: .medium))
                            }
                            .frame(width: 40, height: 40)
                            .padding(.bottom, 3)
                            .accessibilityHidden(true)
                        }
                        Text(kind.shortTitle)
                            .foregroundStyle(.secondary)
                        Text(value.value)
                            .font(.system(size: 13, weight: .semibold)).monospacedDigit()
                            .lineLimit(1).minimumScaleFactor(0.72)
                    }
                    .frame(maxWidth: .infinity)
                } else if model.peekLayout[slot] == .indicators {
                    VStack(spacing: 5) {
                        Text(tr("指示灯")).foregroundStyle(.secondary)
                        HStack(spacing: 5) {
                            ForEach(0..<4, id: \.self) { index in
                                if let kind = model.peekLayout.indicators[index] {
                                    IndicatorIcon(kind: kind, size: 11)
                                        .foregroundStyle(model.indicatorStates[kind] == true
                                            ? (model.indicatorColors ? kind.tint?.color ?? .primary : .primary) : Color.secondary.opacity(0.55))
                                        .accessibilityLabel(kind.title + model.indicatorText(kind))
                                }
                            }
                        }
                    }
                    .frame(maxWidth: .infinity)
                }
            }
        }
        .font(.system(size: 11))
    }

    private func gaugeColor(_ slot: Slot) -> Color {
        switch slot {
        case .ring: .blue
        case .center: .teal
        case .dots: .orange
        }
    }
}
