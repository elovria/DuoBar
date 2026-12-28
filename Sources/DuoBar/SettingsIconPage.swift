import SwiftUI

/// “图标”页：预览、三个位置、底部圆点、大小、颜色。
struct IconSettingsPage: View {
    @Bindable var model: AppModel
    @State private var dropTarget: String?
    @State private var highlightedSlot: Slot?
    @State private var highlightedDot: Int?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var embeddedPercent: Int? {
        model.percentMode == .onRing && model.battery.hasBattery && model.layout[.ring] != nil
            ? model.battery.percent : nil
    }

    var body: some View {
        Section {
            IconPreview(model: model, embeddedPercent: embeddedPercent,
                        highlightedSlot: highlightedSlot, highlightedDot: highlightedDot)
        }

        Section {
            ForEach(Slot.allCases) { slot in
                slotRow(slot)
                    .onHover { inside in
                        if inside { highlightedSlot = slot }
                        else if highlightedSlot == slot { highlightedSlot = nil }
                    }
            }
        } header: {
            HStack {
                Text(tr("图标布局"))
                Spacer()
                Button {
                    withAnimation(.snappy) { model.resetLayout() }
                } label: {
                    Label(tr("恢复默认"), systemImage: "arrow.counterclockwise")
                }
                .buttonStyle(.borderless)
                .font(.callout)
                .disabled(model.layout == .standard)
            }
        }

        if model.layout.usesIndicators {
            Section {
                HStack(alignment: .top, spacing: 6) {
                    ForEach(0 ..< IconLayout.dotCount, id: \.self) { index in
                        if index != 0 { Divider() }
                        IndicatorDotRow(model: model, index: index, dropTarget: $dropTarget, compact: true)
                            .onHover { inside in
                                if inside, model.layout.indicators[index] != nil { highlightedDot = index }
                                else if highlightedDot == index { highlightedDot = nil }
                            }
                    }
                }
                .onDisappear { highlightedDot = nil }
            } header: {
                Text(tr("独立指示灯"))
            }
        }

        Section {
            sizeRow
            Toggle(tr("自动适应较矮的菜单栏"), isOn: $model.fitMenuBar)
            if model.effectiveIconScale < model.iconScale {
                Text(tr("当前显示 \(Int((model.effectiveIconScale * 100).rounded()))%，断开较矮的外接屏后恢复偏好。"))
                    .foregroundStyle(.secondary)
                    .font(.callout)
            }
            if let warning = iconSizeWarning {
                Label {
                    Text(warning)
                } icon: {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundStyle(.orange)
                }
            }
        } header: {
            HStack {
                Text(tr("图标大小"))
                Spacer()
                Button(tr("恢复 100%")) {
                    withAnimation(.snappy) { model.iconScale = 1 }
                }
                .buttonStyle(.borderless)
                .font(.callout)
                .disabled(abs(model.iconScale - 1) < 0.005)
            }
        }

        Section {
            Toggle(isOn: $model.batteryColors) {
                Text(tr("电量变色"))
                Text(tr("电量不高于 20% 且没接电源时变红，低电量模式时变黄。电量放在哪个位置都会变色。"))
            }
            Toggle(tr("接着电源时显示绿色"), isOn: $model.chargingGreen)
                .disabled(!model.batteryColors)
            LabeledContent {
                HStack {
                    Button(tr("预览")) { model.onPreviewPlugIn?() }
                        .disabled(!model.canAnimatePlugIn || reduceMotion)
                        .accessibilityLabel(tr("在菜单栏预览接电动画"))
                        .accessibilityIdentifier("settings.previewPlugIn")
                    Toggle(tr("菜单栏接电动画"), isOn: $model.menuPlugInAnimation)
                        .toggleStyle(.switch)
                        .labelsHidden()
                        .accessibilityIdentifier("settings.menuPlugInAnimation")
                }
            } label: {
                Text(tr("菜单栏接电动画"))
                Text(tr("外圈显示电量时，接入电源会在菜单栏图标上播放一次。"))
            }
            Toggle(isOn: $model.indicatorColors) {
                Text(tr("指示灯亮起时用各自的颜色"))
                Text(tr("比如蓝牙蓝色、麦克风橙色、静音红色。"))
            }
        } header: {
            Text(tr("颜色与动画"))
        } footer: {
            SectionNote(tr("图标带颜色时，DuoBar 会按菜单栏的深浅自己选择黑色或白色。"))
        }
    }

    // MARK: - 三个位置

    @ViewBuilder
    private func slotRow(_ slot: Slot) -> some View {
        let movable = model.layout[slot] != .indicators
        let picker = Picker(selection: Binding(
            get: { model.layout[slot] },
            set: { value in withAnimation(.snappy) { model.setContent(value, for: slot) } }
        )) {
            if model.layout.canClear(slot) {
                Text(tr("不显示")).tag(SlotContent?.none)
                Divider()
            }
            ForEach(MetricKind.allCases) { kind in
                Label(kind.title, systemImage: kind.symbol).tag(SlotContent?.some(.metric(kind)))
            }
            if slot == .dots, model.layout.canSet(.indicators, at: .dots) {
                Divider()
                Label(SlotContent.indicators.title, systemImage: SlotContent.indicators.symbol)
                    .tag(SlotContent?.some(.indicators))
            }
        } label: {
            HStack(spacing: 10) {
                Image(systemName: "line.3.horizontal")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.tertiary)
                    .opacity(movable ? 1 : 0)
                    .accessibilityHidden(true)
                SlotDiagram(slot: slot)
                    .frame(width: 24, height: 24)
                Text(slot.title)
            }
        }
        .help(movable ? slot.hint + "\n" + tr("按住一行拖到另一行上，可以交换两个位置。") : slot.hint)
        .accessibilityIdentifier("settings.slot.\(slot.rawValue)")
        if movable {
            picker.dragRow(id: "slot:\(slot.rawValue)", target: $dropTarget,
                           preview: model.layout[slot]?.title ?? tr("不显示")) { source in
                guard source.hasPrefix("slot:"), let raw = Int(source.dropFirst(5)),
                      let from = Slot(rawValue: raw), from != slot
                else { return false }
                return withAnimation(.snappy) { model.swapSlots(from, slot) }
            }
        } else {
            picker
        }
    }

    // MARK: - 大小

    private var sizeRow: some View {
        let percent = "\(Int((model.iconScale * 100).rounded()))%"
        return HStack(spacing: 12) {
            MenuBarGlyph(state: model.iconState, scale: model.effectiveIconScale, embeddedPercent: embeddedPercent)
                .frame(width: 34, height: 34)
            Slider(value: $model.iconScale, in: MenuBarIcon.scaleRange)
                .labelsHidden()
                .accessibilityLabel(tr("图标大小"))
                .accessibilityValue(percent)
                .accessibilityIdentifier("settings.iconScale")
                .help(tr("拖动滑块无级调节，菜单栏里的图标会跟着变化。"))
            Text(percent)
                .monospacedDigit()
                .frame(width: 42, alignment: .trailing)
                .accessibilityHidden(true)
        }
    }

    /// 图标比某块屏幕的菜单栏还高时提醒：外接显示器的菜单栏通常比刘海屏矮。
    private var iconSizeWarning: String? {
        guard let bar = model.menuBarHeight else { return nil }
        let icon = MenuBarIcon.metrics(scale: model.effectiveIconScale).contentHeight
        guard icon > bar else { return nil }
        return tr("有屏幕的菜单栏只有 \(Int(bar)) 点高，图标超出的部分会被裁掉。")
    }
}
