import SwiftUI

/// 四列永远保留原顺序和空位。鼠标和键盘都能定位到菜单栏的同一个圆点。
struct IndicatorLegend: View {
    let model: AppModel
    @State private var selected: Int?
    @State private var hovered: Int?
    @FocusState private var focused: Int?
    @State private var expanded = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var current: Int? {
        if let selected, model.layout.indicators[selected] != nil { return selected }
        return model.layout.indicators.firstIndex { $0 != nil }
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 2) {
                ForEach(0 ..< IconLayout.dotCount, id: \.self) { index in
                    cell(index)
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
            if let current, let kind = model.layout.indicators[current] {
                IndicatorControlRow(model: model, kind: kind)
                    .id(current)
                    .transition(.opacity)
            } else {
                MenuNote(text: tr("四个位置都是空的。请选择要显示的指示灯。"))
            }
            MenuDivider()
            MenuItem(title: tr("选择显示哪些指示灯…")) { model.openSettings(page: .indicators) }
        }
        .onChange(of: hovered ?? focused) { _, index in model.focusedDot = index }
        .onChange(of: model.panelClosing) { _, closing in
            model.focusedDot = closing ? nil : (hovered ?? focused)
        }
        .onDisappear { model.focusedDot = nil }
        .onAppear {
            guard !reduceMotion else { expanded = true; return }
            withAnimation(.spring(duration: 0.24, bounce: 0.08)) { expanded = true }
        }
    }

    private func cell(_ index: Int) -> some View {
        let kind = model.layout.indicators[index]
        let state = kind.flatMap { model.indicatorStates[$0] }
        let isOn = state == true
        let tint = (model.indicatorColors ? kind?.tint?.color : nil) ?? Color.primary
        let emphasis = (hovered ?? focused) == index
        let staticDots = reduceMotion
        let caption = kind.map { model.indicatorText($0) } ?? tr("未设置")
        let shortCaption = kind == .bluetooth && model.bluetoothAccess != .granted ? tr("需授权") : caption
        return Button {
            guard kind != nil else {
                model.openSettings(page: .indicators)
                return
            }
            withAnimation(reduceMotion ? nil : .easeOut(duration: 0.14)) { selected = index }
        } label: {
            VStack(spacing: 3) {
                ZStack {
                    if isOn {
                        Circle().fill(tint)
                    } else {
                        Circle().strokeBorder(Color.secondary, style: StrokeStyle(
                            lineWidth: 1.5, dash: state == nil ? [2, 2] : []))
                    }
                }
                .frame(width: 10, height: 10)
                .scaleEffect(emphasis && !reduceMotion ? 1.2 : 1)
                .keyframeAnimator(initialValue: CGFloat(1), trigger: isOn) { dot, scale in
                    dot.scaleEffect(staticDots ? 1 : scale)
                } keyframes: { _ in
                    CubicKeyframe(1.22, duration: 0.095)
                    CubicKeyframe(1, duration: 0.145)
                }
                .offset(x: expanded ? 0 : (1.5 - CGFloat(index)) * 60, y: expanded ? 0 : -12)
                .padding(.vertical, 3)
                Text(kind?.legendTitle ?? tr("空位"))
                    .font(.system(size: 12, weight: .medium))
                Text(shortCaption)
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
            }
            .lineLimit(1)
            .minimumScaleFactor(0.82)
            .frame(maxWidth: .infinity, minHeight: 58)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(emphasis ? Color.primary.opacity(0.1)
                          : current == index ? Color.accentColor.opacity(0.11) : .clear)
            )
            .contentShape(Rectangle())
            .animation(reduceMotion ? nil : .easeOut(duration: 0.12), value: emphasis)
        }
        .buttonStyle(.plain)
        .focused($focused, equals: index)
        .onHover { inside in
            if inside { hovered = index }
            else if hovered == index { hovered = nil }
        }
        .accessibilityLabel(tr("圆点 \(index + 1)，\(kind?.title ?? tr("空位"))"))
        .accessibilityValue(caption)
        .help(kind?.summary ?? tr("设置这个位置的指示灯"))
    }
}

extension IndicatorKind {
    var legendTitle: String {
        switch self {
        case .microphone: tr("麦克风")
        case .memoryPressure: tr("内存")
        case .headphones: tr("蓝牙音频输出")
        case .externalDisplay: tr("外接屏")
        case .internet: tr("网络路径指示")
        case .charging: tr("充电")
        case .pluggedIn: tr("外接电源")
        case .diskLow: tr("磁盘空间")
        case .lowPower: tr("低电量")
        case .lowBattery: tr("电量预警")
        default: title
        }
    }
}
