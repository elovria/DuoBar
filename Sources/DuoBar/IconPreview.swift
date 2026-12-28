import SwiftUI

/// 实际大小的菜单栏与放大镜共用一份图标状态，预览的外观仅在本页生效。
struct IconPreview: View {
    let model: AppModel
    let embeddedPercent: Int?
    var highlightedSlot: Slot?
    var highlightedDot: Int?
    @Environment(\.colorScheme) private var scheme
    @State private var overrideScheme: ColorScheme?
    @State private var showingPanel = false

    private var appearance: ColorScheme { overrideScheme ?? scheme }
    private var dark: Bool { appearance == .dark }

    var body: some View {
        VStack(spacing: 10) {
            desktop
                .environment(\.colorScheme, appearance)
                .popover(isPresented: $showingPanel, arrowEdge: .bottom) {
                    SplitPreview(model: model)
                        .presentationBackground(Color(nsColor: .windowBackgroundColor))
                        .preferredColorScheme(appearance)
                }
            HStack(spacing: 8) {
                Text(tr("当前场景"))
                    .fixedSize()
                    .accessibilityHidden(true)
                Picker(tr("当前场景"), selection: Binding(
                    get: { model.sceneBook.current.id },
                    set: { model.chooseScene($0) }
                )) {
                    ForEach(model.sceneBook.scenes) { scene in
                        Label(scene.displayName, systemImage: scene.symbol).tag(scene.id)
                    }
                }
                .labelsHidden()
                .fixedSize()
                .help(tr("布局和指示灯会自动保存到当前场景。"))
                .accessibilityIdentifier("settings.scene")

                Spacer(minLength: 0)
                Button {
                    showingPanel.toggle()
                } label: {
                    ViewThatFits(in: .horizontal) {
                        Label(tr("预览面板"), systemImage: "play.fill").fixedSize()
                        Image(systemName: "play.circle.fill").font(.title3)
                    }
                }
                .buttonStyle(.borderless)
                .foregroundStyle(Color.accentColor)
                .padding(.trailing, 4)
                .accessibilityLabel(tr("预览面板"))
                .help(tr("点击预览打开面板时的拆分动画"))
                .accessibilityIdentifier("settings.previewPanel")

                Picker(tr("预览外观"), selection: Binding(get: { appearance }, set: { overrideScheme = $0 })) {
                    Label(tr("浅色"), systemImage: "sun.max.fill").tag(ColorScheme.light)
                    Label(tr("深色"), systemImage: "moon.fill").tag(ColorScheme.dark)
                }
                .pickerStyle(.segmented)
                .labelStyle(.iconOnly)
                .labelsHidden()
                .fixedSize()
                .help(tr("预览外观"))
                .accessibilityIdentifier("settings.previewAppearance")
            }
        }
    }

    private var desktop: some View {
        let state = model.iconState
        let scale = CGFloat(model.effectiveIconScale)
        let highlight = highlightedSlot.flatMap { model.layout[$0] == nil ? nil : $0 }
        let shape = RoundedRectangle(cornerRadius: 12, style: .continuous)
        return Button { showingPanel.toggle() } label: {
            VStack(spacing: 0) {
                MenuBarMock(state: state, scale: scale, percentTitle: model.percentTitle,
                            embeddedPercent: embeddedPercent, embeddedProgress: 1, dark: dark, desktop: true)
                    .fixedSize(horizontal: false, vertical: true)
                Canvas { context, size in
                    let center = CGPoint(x: size.width / 2, y: size.height / 2)
                    for slot in Slot.allCases {
                        let marks = DuoParts.combined(state, center: center, radius: 26,
                                                      style: .menuBar(scale: scale),
                                                      embeddedPercent: embeddedPercent, embeddedPercentProgress: 1,
                                                      only: slot, motion: .init(focusedDot: highlightedDot))
                        let dimmed = highlight != nil && highlight != slot
                        context.draw(dimmed ? [.layer(alpha: 0.25, marks)] : marks,
                                     color: dark ? .white : .black.opacity(0.85))
                    }
                }
                .frame(width: 86, height: 86)
                .background { lens }
                .frame(maxHeight: .infinity)
            }
            // 拖动大小滑块时只调整图标，保持下方控件的位置不变。
            .frame(maxWidth: .infinity)
            .frame(height: 146)
            .background { PreviewLandscape(dark: dark) }
            .clipShape(shape)
            .overlay { shape.strokeBorder(.primary.opacity(0.09), lineWidth: 0.5) }
            .contentShape(shape)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(tr("预览面板"))
        .accessibilityValue(model.layout.summary)
        .accessibilityIdentifier("settings.previewIcon")
        .help(tr("点击预览打开面板时的拆分动画"))
    }

    @ViewBuilder private var lens: some View {
        if #available(macOS 26, *) {
            Circle().fill((dark ? Color.black : .white).opacity(0.48))
                .glassEffect(.regular.interactive(), in: .circle)
                .shadow(color: .black.opacity(0.13), radius: 6, y: 3)
        } else {
            Circle().fill(.regularMaterial)
                .overlay(Circle().strokeBorder(.white.opacity(dark ? 0.25 : 0.85), lineWidth: 1))
                .shadow(color: .black.opacity(0.16), radius: 7, y: 3)
        }
    }
}

/// 在弹出面板里演示真实的拆分过程，避免在编辑中把后面的表单推离原位。
private struct SplitPreview: View {
    let model: AppModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var split = false

    var body: some View {
        PanelTiles(model: model, progress: reduceMotion || split ? 1 : 0)
            .frame(width: 300)
            .padding(12)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(tr("预览面板"))
            .accessibilityValue(model.layout.summary)
            .task {
                guard !reduceMotion else { return }
                try? await Task.sleep(for: .milliseconds(200))
                guard !Task.isCancelled else { return }
                withAnimation(.spring(duration: 0.65, bounce: 0.2)) { split = true }
            }
    }
}

/// 随预览外观变化的湖景。只随画布尺寸和深浅色重绘，不依赖实时读数。
private struct PreviewLandscape: View {
    let dark: Bool

    var body: some View {
        Canvas { context, size in
            let w = size.width, h = size.height
            func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x * w, y: y * h) }
            func color(_ day: UInt32, _ night: UInt32) -> Color {
                let rgb = dark ? night : day
                return Color(red: Double(rgb >> 16) / 255, green: Double(rgb >> 8 & 255) / 255,
                             blue: Double(rgb & 255) / 255)
            }
            let sky = Path(CGRect(origin: .zero, size: size))
            context.fill(sky, with: .linearGradient(Gradient(colors: [
                color(0x66baff, 0x101945), color(0xc1e1ff, 0x3659a3), color(0xffdac9, 0x8b81c8)
            ]), startPoint: point(0, 0.15), endPoint: point(0, 0.74)))
            let sun = point(0.255, 0.47)
            context.fill(sky, with: .radialGradient(Gradient(colors: [
                color(0xfff4d7, 0xabceff).opacity(dark ? 0.42 : 1),
                color(0xffcfbb, 0x90abff).opacity(dark ? 0.13 : 0.63), .clear
            ]), center: sun, startRadius: 0, endRadius: h * 0.95))
            if dark {
                for (x, y) in [(0.08, 0.34), (0.13, 0.46), (0.19, 0.32), (0.32, 0.4), (0.37, 0.37),
                               (0.63, 0.42), (0.7, 0.3), (0.74, 0.38), (0.81, 0.27)] {
                    context.fill(Path(ellipseIn: CGRect(x: w * x, y: h * y, width: 1.4, height: 1.4)),
                                 with: .color(.white.opacity(0.68)))
                }
            }
            context.fill(Path(ellipseIn: CGRect(x: sun.x - 11, y: sun.y - 11, width: 22, height: 22)),
                         with: .color(color(0xfffbed, 0xe9f6ff)))
            func ridge(_ from: CGPoint, _ to: CGPoint, _ colors: [Color], _ path: (inout Path) -> Void) {
                var layer = Path()
                path(&layer)
                layer.addLine(to: point(1, 1))
                layer.addLine(to: point(0, 1))
                layer.closeSubpath()
                context.fill(layer, with: .linearGradient(Gradient(colors: colors), startPoint: from, endPoint: to))
            }
            ridge(point(0, 0.4), point(0.8, 0.9), [color(0xbcaff1, 0x494f9d), color(0xffd6cc, 0x6c68a7),
                                                    color(0x87b5f8, 0x3747a2)]) { path in
                path.move(to: point(0, 0.45))
                path.addCurve(to: point(0.39, 0.56), control1: point(0.16, 0.32), control2: point(0.18, 0.85))
                path.addCurve(to: point(0.7, 0.52), control1: point(0.55, 0.35), control2: point(0.55, 0.79))
                path.addCurve(to: point(1, 0.58), control1: point(0.82, 0.32), control2: point(0.94, 0.61))
            }
            ridge(point(0.12, 0.4), point(0.85, 0.78), [color(0x8384dc, 0x273980), color(0xa1d2fc, 0x425ca8),
                                                         color(0x4d84e8, 0x172563)]) { path in
                path.move(to: point(0, 0.56))
                path.addCurve(to: point(0.55, 0.69), control1: point(0.21, 0.39), control2: point(0.22, 0.96))
                path.addCurve(to: point(1, 0.31), control1: point(0.74, 0.54), control2: point(0.75, 0.18))
            }
            ridge(point(0.24, 0.74), point(0.24, 1), [color(0xffefe7, 0x96a9ee), color(0x4ba8fb, 0x124a97)]) { path in
                path.move(to: point(0, 0.74))
                path.addLine(to: point(1, 0.74))
            }
            ridge(point(0.32, 0.91), point(0.91, 0.43), [color(0x8adffa, 0x3973bc), color(0x398af4, 0x1b509c),
                                                         color(0x2845ba, 0x0d1951)]) { path in
                path.move(to: point(0, 0.87))
                path.addCurve(to: point(0.65, 0.76), control1: point(0.18, 0.85), control2: point(0.45, 0.94))
                path.addCurve(to: point(1, 0.42), control1: point(0.83, 0.62), control2: point(0.87, 0.29))
            }
            ridge(point(0, 0.54), point(0.42, 1.12), [color(0x4257cc, 0x14226a), color(0x318ff8, 0x225eb3),
                                                        color(0x6de4fb, 0x3f9cd9)]) { path in
                path.move(to: point(0, 0.41))
                path.addCurve(to: point(0.28, 0.83), control1: point(0.12, 0.45), control2: point(0.12, 0.72))
                path.addCurve(to: point(1, 1.1), control1: point(0.47, 0.97), control2: point(0.65, 1.02))
            }
            ridge(point(0.63, 0.86), point(1, 1), [color(0x359efe, 0x193883), color(0x182ca8, 0x050e35)]) { path in
                path.move(to: point(0, 1.15))
                path.addCurve(to: point(1, 0.58), control1: point(0.78, 1.22), control2: point(0.85, 0.78))
            }
        }
        .accessibilityHidden(true)
    }
}
