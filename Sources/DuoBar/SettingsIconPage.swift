import SwiftUI

/// “图标”页：预览、三个位置、底部圆点、大小、颜色。
struct IconSettingsPage: View {
    @Bindable var model: AppModel
    @State private var dropTarget: String?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Section {
            IconPreview(model: model)
            Picker(tr("正在编辑"), selection: Binding(
                get: { model.sceneBook.current.id },
                set: { model.chooseScene($0) }
            )) {
                ForEach(model.sceneBook.scenes) { scene in
                    Text(scene.displayName).tag(scene.id)
                }
            }
        } footer: {
            SectionNote(tr("点胶囊慢放拆分动画。下方修改会自动存入所选场景。"))
        }

        Section {
            ForEach(Slot.allCases) { slot in
                slotRow(slot)
            }
        } header: {
            Text(tr("三个位置"))
        } footer: {
            SectionNote(tr("按住一行拖到另一行上，可以交换两个位置。")) {
                Button(tr("恢复默认")) {
                    withAnimation(.snappy) { model.resetLayout() }
                }
            }
        }

        if model.layout.usesIndicators {
            Section {
                ForEach(0 ..< IconLayout.dotCount, id: \.self) { index in
                    IndicatorDotRow(model: model, index: index, dropTarget: $dropTarget)
                }
            } header: {
                Text(tr("独立指示灯"))
            } footer: {
                SectionNote(tr("底部 4 个圆点各自显示一项开关状态，按住一行拖到另一行上可以交换。"))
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
            Text(tr("图标大小"))
        } footer: {
            SectionNote(tr("拖动滑块无级调节，菜单栏里的图标会跟着变化。")) {
                Button(tr("恢复 100%")) {
                    withAnimation(.snappy) { model.iconScale = 1 }
                }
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

    private func slotRow(_ slot: Slot) -> some View {
        Picker(selection: Binding(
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
                SlotDiagram(slot: slot)
                    .frame(width: 26, height: 28)
                RowLabel(title: slot.title, detail: slot.hint)
            }
        }
        .dragRow(id: "slot:\(slot.rawValue)", target: $dropTarget,
                 preview: model.layout[slot]?.title ?? tr("不显示")) { source in
            guard source.hasPrefix("slot:"), let raw = Int(source.dropFirst(5)),
                  let from = Slot(rawValue: raw), from != slot
            else { return false }
            return withAnimation(.snappy) { model.swapSlots(from, slot) }
        }
    }

    // MARK: - 大小

    private var sizeRow: some View {
        LabeledContent(tr("大小")) {
            HStack(spacing: 8) {
                Image(systemName: "circle")
                    .imageScale(.small)
                    .foregroundStyle(.secondary)
                Slider(value: $model.iconScale, in: MenuBarIcon.scaleRange)
                Image(systemName: "circle")
                    .imageScale(.large)
                    .foregroundStyle(.secondary)
                Text("\(Int((model.iconScale * 100).rounded()))%")
                    .monospacedDigit()
                    .frame(width: 42, alignment: .trailing)
            }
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

/// 最上面的预览：左边是面板顶部的胶囊，点一下播放和面板里一样的拆分动画；右边是菜单栏里的实际效果。
private struct IconPreview: View {
    let model: AppModel
    @State private var split = false
    @State private var demo: Task<Void, Never>?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var embeddedPercent: Int? {
        model.battery.hasBattery && model.layout[.ring] != nil ? model.battery.percent : nil
    }

    var body: some View {
        // 窗口窄的时候，菜单栏的样子换到下面。
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 20) {
                glyph
                menuBars
            }
            VStack(spacing: 12) {
                glyph
                menuBars
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 6)
        .onAppear {
            guard !reduceMotion else { return }
            demo = Task { @MainActor in
                try? await Task.sleep(for: .seconds(0.6))
                guard !Task.isCancelled else { return }
                playDemo()
            }
        }
        .onChange(of: reduceMotion) { if reduceMotion { demo?.cancel(); split = false } }
        .onDisappear { demo?.cancel() }
    }

    /// 面板顶部的胶囊，和面板里用的是同一份，平时是合起来的样子。
    private var glyph: some View {
        Button(action: playDemo) {
            PanelTiles(model: model, progress: split ? 1 : 0, shrinksWhenMerged: true)
                .frame(width: 300)
                .padding(10)
                .background(.fill.quaternary,
                            in: RoundedRectangle(cornerRadius: MenuPanelController.cornerRadius, style: .continuous))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(tr("点击预览打开面板时的拆分动画"))
    }

    private var menuBars: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach([false, true], id: \.self) { dark in
                MenuBarMock(state: model.iconState, scale: CGFloat(model.effectiveIconScale),
                            percentTitle: model.percentTitle,
                            embeddedPercent: embeddedPercent,
                            embeddedProgress: model.percentMode == .onRing ? 1 : 0,
                            dark: dark)
            }
        }
        .fixedSize()
    }

    /// 平时是合起来的样子：拆开，停一会儿，再合回去。
    private func playDemo() {
        demo?.cancel()
        guard !reduceMotion else {
            split.toggle()
            return
        }
        demo = Task { @MainActor in
            // 设置里慢放，方便辨认每个部件如何拆分。
            withAnimation(.spring(duration: 0.65, bounce: 0.2)) { split = true }
            try? await Task.sleep(for: .seconds(2.2))
            guard !Task.isCancelled else { return }
            withAnimation(.spring(duration: 0.65, bounce: 0.1)) { split = false }
        }
    }
}
