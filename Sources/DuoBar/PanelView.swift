import SwiftUI

/// 面板里展开的一块详情。
enum PanelTab: Hashable, Sendable {
    /// 某个位置显示的内容。
    case slot(Slot)
    /// 网络不在图标上时，单独的 Wi-Fi 控制。
    case wifi
}

/// 点击菜单栏图标后弹出的面板，样子和 macOS 26 的控制中心、菜单栏菜单一致：
/// 平时是几个控制中心样式的胶囊（见 PanelTiles），点其中一个就收起其他的，下面展开系统菜单样式的详情。
/// 打开时胶囊从同一个位置滑开，三合一图标跟着拆开，和 iPhone Duo 打开控制中心时一样。
struct PanelView: View {
    let model: AppModel
    /// 仅用于渲染预览：展开的详情。
    var previewTab: PanelTab?
    /// 仅用于渲染预览：固定的拆分进度，0 是合体，1 是拆开。
    var previewSplit: CGFloat?
    var previewExtra: PanelExtra?
    @State private var selectedExtra: PanelExtra?
    @State private var selectedTab: PanelTab?
    @State private var split = false
    /// 收着时稍微缩小：打开时从菜单栏方向放大出来，收起时再缩回去。
    @State private var shrunk = true
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var tab: PanelTab? { previewTab ?? selectedTab }
    private var extra: PanelExtra? { previewExtra ?? selectedExtra }
    private var showingPeek: Bool { model.peeking && tab == nil && extra == nil }
    private var detailTransition: AnyTransition {
        reduceMotion ? .opacity : .opacity.combined(with: .offset(y: -8))
    }

    private var splitProgress: CGFloat {
        if let previewSplit { return previewSplit }
        if previewTab != nil || previewExtra != nil { return 1 }
        return split ? 1 : 0
    }

    private static var floating: Bool { MenuPanelController.floatingGlass }

    var body: some View {
        VStack(alignment: .leading, spacing: Self.floating ? 8 : 0) {
            PanelTiles(model: model, progress: splitProgress, selected: tab, onSelect: toggle)
                .opacity(showingPeek ? 0 : 1)
                .accessibilityHidden(showingPeek)
                .allowsHitTesting(!showingPeek)
                .overlay { if showingPeek { PeekReadings(model: model) } }
                .padding(.horizontal, Self.floating ? 0 : 10)
                .padding(.top, Self.floating ? 0 : 10)
                .padding(.bottom, Self.floating ? 0 : 4)

            if let tab {
                detail(tab)
                    .panelCard()
                    .padding(.top, Self.floating ? 0 : 4)
                    .transition(detailTransition)
            } else if let extra {
                Group {
                    switch extra {
                    case .scenes: ScenePickerPanel(model: model)
                    case .recent: RecentChangesPanel(model: model)
                    }
                }
                .panelCard()
                .transition(detailTransition)
            }
            if let release = model.availableUpdate {
                if !Self.floating { MenuDivider() }
                updateRow(release)
                    .panelCard()
            }
            // 只有一整块底板时，按钮和上面的内容之间隔一条线；每块各自是玻璃时靠间距分开。
            if !Self.floating, tab != nil || extra != nil || model.availableUpdate != nil {
                MenuDivider()
            }
            footer
            .padding(.horizontal, Self.floating ? 0 : 10)
            .padding(.top, Self.floating ? 0 : 4)
        }
        // 每块玻璃四周留出阴影和高光的位置。
        .padding(.horizontal, Self.floating ? MenuPanelController.floatingInset : 0)
        .padding(.top, Self.floating ? MenuPanelController.floatingTopInset : 0)
        .padding(.bottom, Self.floating ? MenuPanelController.floatingInset : 10)
        .frame(width: MenuMetrics.width, alignment: .top)
        .id(model.language)
        .environment(\.locale, model.language.locale)
        .scaleEffect(animates && shrunk && !reduceMotion ? 0.975 : 1, anchor: .topLeading)
        .onChange(of: model.layout) {
            guard animates else { return }
            selectedTab = nil
            model.focusedDot = nil
        }
        .onChange(of: model.panelVisible, initial: true) { _, visible in
            guard animates else { return }
            if visible {
                appear()
            } else {
                // 下次打开时重新从合体开始，也回到只有胶囊的样子。
                var transaction = Transaction()
                transaction.disablesAnimations = true
                withTransaction(transaction) {
                    selectedTab = nil
                    selectedExtra = nil
                    split = false
                    shrunk = true
                }
            }
        }
        .onChange(of: model.panelClosing) { _, closing in
            guard animates else { return }
            if closing {
                disappear()
            } else if model.panelVisible {
                // 收起动画还没播完又被打开。
                appear()
            }
        }
        .onChange(of: showsWiFiDetail, initial: true) { _, visible in
            model.wifiDetailVisible = visible
        }
        .onChange(of: showsTraffic, initial: true) { _, visible in
            model.panelShowsTraffic = visible
        }
        .onChange(of: showsBatteryDetail, initial: true) { _, visible in
            model.batteryDetailVisible = visible
        }
    }

    private var footer: some View {
        let name = model.sceneBook.current.displayName
        return HStack(spacing: 7) {
            CapsuleButton(title: name.count <= 4 || model.sceneBook.current.preset != nil ? name : tr("场景"), symbol: "square.stack.3d.up",
                          help: tr("切换场景，当前为\(name)"), selected: extra == .scenes) { toggleExtra(.scenes) }
                .accessibilityLabel(tr("切换场景，当前为\(name)"))
                .accessibilityIdentifier("panel.scenes")
            CapsuleButton(title: tr("最近变化"), symbol: "clock.arrow.circlepath",
                          help: tr("查看最近三次状态变化"), selected: extra == .recent) { toggleExtra(.recent) }
                .accessibilityIdentifier("panel.recent")
            CapsuleButton(title: tr("设置"), symbol: "gearshape", help: tr("打开 DuoBar 设置")) { model.openSettings() }
                .labelStyle(.iconOnly)
                .frame(width: 36)
            CapsuleButton(title: tr("退出"), symbol: "power", help: tr("退出 DuoBar")) { NSApp.terminate(nil) }
                .labelStyle(.iconOnly)
                .frame(width: 36)
        }
    }

    private var showsWiFiControls: Bool {
        model.showWiFiControls && model.network.hasWiFiHardware
    }

    private var showsWiFiDetail: Bool {
        guard model.panelVisible, showsWiFiControls else { return false }
        switch tab {
        case .wifi: return true
        case let .slot(slot): return model.layout[slot] == .metric(.network)
        case nil: return false
        }
    }

    private var showsTraffic: Bool {
        guard model.panelVisible, !showingPeek else { return false }
        switch tab {
        case .wifi: return true
        case let .slot(slot):
            return model.layout[slot] == .metric(.network) || model.layout[slot] == .metric(.throughput)
        case nil:
            return model.network.link != .none && (showsWiFiControls || model.layout.metricKinds.contains(.network)
                || model.layout.metricKinds.contains(.throughput))
        }
    }

    private var showsBatteryDetail: Bool {
        guard case let .slot(slot) = tab else { return false }
        return model.layout[slot] == .metric(.battery)
    }

    /// 预览（设置窗口里、开发截图）固定样子，不播放打开和收起的动画。
    private var animates: Bool { previewTab == nil && previewSplit == nil && previewExtra == nil }

    /// 打开：胶囊从一个拆成几个，整个面板从菜单栏方向放大出来。
    private func appear() {
        guard !reduceMotion else {
            split = true
            shrunk = false
            return
        }
        withAnimation(.spring(duration: 0.24, bounce: 0.08)) {
            split = true
            shrunk = false
        }
    }

    /// 首页胶囊合拢，详情页的标题留在原位，整个面板缩回菜单栏方向，
    /// 窗口同时淡出（见 MenuPanelController.close）。
    private func disappear() {
        guard !reduceMotion else { return }
        withAnimation(.smooth(duration: MenuPanelController.closeDuration)) {
            split = false
            shrunk = true
        }
    }

    private func toggle(_ target: PanelTab) {
        withAnimation(reduceMotion ? nil : .snappy(duration: 0.2)) {
            selectedExtra = nil
            selectedTab = selectedTab == target ? nil : target
        }
    }

    private func toggleExtra(_ target: PanelExtra) {
        withAnimation(reduceMotion ? nil : .snappy(duration: 0.2)) {
            selectedTab = nil
            selectedExtra = selectedExtra == target ? nil : target
        }
    }

    // MARK: - 展开的详情

    @ViewBuilder
    private func detail(_ tab: PanelTab) -> some View {
        switch tab {
        case .wifi:
            WiFiSection(model: model)
        case let .slot(slot):
            switch model.layout[slot] {
            case .metric(.network): networkDetail
            case .metric(.battery): BatteryDetail(model: model)
            case .metric(.volume): VolumeDetail(model: model)
            case let .metric(kind): metricDetail(kind)
            case .indicators: IndicatorLegend(model: model)
            case nil: EmptyView()
            }
        }
    }

    @ViewBuilder
    private var networkDetail: some View {
        if showsWiFiControls {
            WiFiSection(model: model)
        } else {
            VStack(alignment: .leading, spacing: 0) {
                MenuTitleRow(title: tr("网络")) { EmptyView() }
                ForEach(model.reading(.network).rows, id: \.label) { MenuValueRow(label: $0.label, value: $0.value) }
                if model.network.wifiAssociated {
                    ssidRow
                }
                MenuDivider()
                TrafficChart(history: model.traffic)
                MenuDivider()
                MenuItem(title: tr("网络设置…")) { model.openSystemSettings(.network) }
            }
        }
    }

    @ViewBuilder
    private var ssidRow: some View {
        if let ssid = model.network.ssid {
            MenuValueRow(label: tr("Wi-Fi 名称"), value: ssid)
        } else {
            MenuItem(title: model.ssidAccess == .denied ? tr("去开启定位权限，显示 Wi-Fi 名称…") : tr("显示 Wi-Fi 名称…")) {
                model.requestSSIDAccess()
            }
            .help(tr("macOS 只把 Wi-Fi 名称提供给有定位权限的 App，DuoBar 不会读取你的位置。"))
        }
    }

    private func metricDetail(_ kind: MetricKind) -> some View {
        let reading = model.reading(kind)
        return VStack(alignment: .leading, spacing: 0) {
            if kind == .throughput {
                TrafficChart(history: model.traffic)
            } else {
                MenuTitleRow(title: kind.title) {
                    Text(reading.value)
                        .font(.system(size: 13))
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                }
                ForEach(reading.rows, id: \.label) { MenuValueRow(label: $0.label, value: $0.value) }
            }
            if let action = action(for: kind) {
                MenuDivider()
                MenuItem(title: action.title, action: action.run)
            }
        }
    }

    private func action(for kind: MetricKind) -> (title: String, run: () -> Void)? {
        switch kind {
        case .cpu, .gpu, .memory, .throughput: (tr("活动监视器…"), { model.openActivityMonitor() })
        case .disk: (tr("存储空间…"), { model.openSystemSettings(.storage) })
        case .accessory: (tr("蓝牙设置…"), { model.openSystemSettings(.bluetooth) })
        case .battery, .network, .volume: nil
        }
    }

    // MARK: - 更新

    private func updateRow(_ release: ReleaseInfo) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            MenuRow(title: tr("DuoBar \(release.version) 可以更新"), subtitle: updateProgress ?? tr("查看更新内容"),
                    action: updateProgress == nil ? { model.openReleasePage() } : nil) {
                IconCircle(symbol: "arrow.down", active: true)
            } trailing: {
                if updateProgress != nil {
                    ProgressView()
                        .controlSize(.small)
                } else {
                    Button(tr("立即更新")) { model.installUpdate() }
                        .controlSize(.small)
                        .help(tr("下载并校验新版本，替换当前的 DuoBar 后自动重新打开"))
                    Button {
                        model.skipUpdate()
                    } label: {
                        Image(systemName: "xmark")
                    }
                    .buttonStyle(.borderless)
                    .help(tr("跳过这个版本"))
                }
            }
            if let message = model.updateMessage {
                MenuNote(text: message, color: .red)
            }
        }
    }

    private var updateProgress: String? {
        switch model.updateStatus {
        case .downloading: tr("正在下载…")
        case .installing: tr("正在安装…")
        case .idle, .checking, .upToDate, .available: nil
        }
    }
}

// MARK: - 指示灯

/// 指示灯的一行：点整行打开对应的设置（VPN 打开 VPN 设置，内存紧张打开活动监视器）；
/// Wi-Fi 和静音在右边另有开关，可以直接开关。
struct IndicatorControlRow: View {
    let model: AppModel
    let kind: IndicatorKind

    var body: some View {
        let on = model.indicatorStates[kind] == true
        HStack(spacing: 9) {
            Button {
                model.openSettings(for: kind)
            } label: {
                HStack(spacing: 9) {
                    IconCircle(active: on, tint: on && model.indicatorColors ? kind.tint?.color : nil) {
                        IndicatorIcon(kind: kind, size: 12)
                    }
                    Text(kind.title)
                        .font(.system(size: 13))
                    Spacer(minLength: 8)
                    if !hasSwitch, !needsPermission {
                        Text(model.indicatorText(kind))
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                    }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help(tr("\(kind.summary)点一下打开“\(kind.settingsTitle)”。"))
            control
        }
        .frame(minHeight: 32)
        .menuRowHighlight()
    }

    private var hasSwitch: Bool {
        (kind == .wifi && model.showWiFiControls && model.network.hasWiFiHardware) || kind == .muted
    }

    private var needsPermission: Bool {
        kind == .bluetooth && model.bluetoothAccess == .denied
    }

    @ViewBuilder
    private var control: some View {
        if kind == .wifi, hasSwitch {
            Toggle("Wi-Fi", isOn: Binding(
                get: { model.network.wifiPowered },
                set: { model.setWiFiPower($0) }
            ))
            .toggleStyle(.switch)
            .controlSize(.small)
            .labelsHidden()
            .disabled(model.wifiSwitching || model.joiningSSID != nil)
        } else if kind == .muted {
            Toggle(tr("静音"), isOn: Binding(
                get: { model.indicatorStates[.muted] == true },
                set: { model.setMuted($0) }
            ))
            .toggleStyle(.switch)
            .controlSize(.small)
            .labelsHidden()
        } else if needsPermission {
            Button(tr("开启权限")) { model.requestBluetoothAccess() }
                .controlSize(.small)
        }
    }
}

// MARK: - 电池

/// 详情里的电量条只在充电时出现。高光被裁剪在真实电量之内，电量条本身不来回涨落。
private struct ChargingMeter: View {
    let percent: Int
    let tint: Color
    let allowsMotion: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GeometryReader { geometry in
            let width = geometry.size.width * CGFloat(min(100, max(0, percent))) / 100
            Capsule().fill(.primary.opacity(0.12))
                .overlay(alignment: .leading) {
                    tint
                        .frame(width: width)
                        .overlay(alignment: .leading) {
                            if allowsMotion && !reduceMotion && width > 0 {
                                Highlight(width: width)
                            }
                        }
                        .clipShape(Capsule())
                }
        }
        .frame(height: 5)
        .padding(.horizontal, MenuMetrics.inset)
        .padding(.bottom, 6)
        .accessibilityHidden(true)
    }

    private struct Highlight: View {
        let width: CGFloat
        @State private var atEnd = false

        var body: some View {
            let band = min(58, max(12, width * 0.65))
            LinearGradient(colors: [.white.opacity(0), .white.opacity(0.82), .white.opacity(0)],
                           startPoint: .leading, endPoint: .trailing)
                .frame(width: band)
                .offset(x: atEnd ? width : -band)
                .task {
                    // 离开详情或收起面板时视图移除，休眠随任务自动取消。
                    while !Task.isCancelled {
                        atEnd = false
                        do { try await Task.sleep(for: .milliseconds(200)) } catch { return }
                        withAnimation(.easeInOut(duration: 1.05)) { atEnd = true }
                        do { try await Task.sleep(for: .seconds(2.8)) } catch { return }
                    }
                }
        }
    }
}

/// 在系统电池菜单的电源与续航信息后显示健康度。
private struct BatteryDetail: View {
    let model: AppModel

    var body: some View {
        let battery = model.battery
        VStack(alignment: .leading, spacing: 0) {
            let chargeTint: Color = battery.lowPowerMode ? .yellow : .green
            MenuTitleRow(title: battery.hasBattery ? tr("电池") : tr("电源")) {
                if battery.hasBattery {
                    if battery.isActivelyCharging {
                        Image(systemName: "bolt.fill")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(chargeTint)
                            .accessibilityLabel(tr("正在充电"))
                    }
                    Text("\(battery.percent)%")
                        .font(.system(size: 13))
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                }
            }
            if battery.isActivelyCharging {
                ChargingMeter(percent: battery.percent, tint: chargeTint,
                              allowsMotion: model.panelVisible && !model.panelClosing && !battery.lowPowerMode)
            }
            MenuNote(text: battery.powerSourceText)
            ForEach(battery.statusLines(limit: model.chargeLimit, starting: model.chargeStarting,
                                        pausedLimit: model.pausedChargeLimit), id: \.self) { MenuNote(text: $0) }
            if model.chargeLimit?.canOverride == true, battery.power != .battery, !model.chargeStarting {
                MenuItem(title: model.chargingToFullRequested ? tr("正在请求充满电…") : tr("立即充满电"),
                         enabled: !model.chargingToFullRequested) {
                    model.chargeToFullNow()
                }
                .padding(.top, 2)
            }
            if let message = model.chargeMessage {
                MenuNote(text: message, color: .red)
            }

            if battery.hasBattery {
                MenuValueRow(label: tr("电池健康度"), value: model.batteryHealth.state.text)
                    .padding(.top, 4)
                    .accessibilityElement(children: .combine)
                    .accessibilityIdentifier("battery.health")
                    .help(tr("最大容量是电池当前可储存的电量相对于全新时的百分比。循环次数由 macOS 提供。"))
                    .task { await model.batteryHealth.refreshIfNeeded() }
            }

            MenuDivider()
            MenuSectionHeader(title: tr("能耗模式"))
            MenuRow(title: battery.energyModeText, subtitle: tr("在电池设置中更改"),
                    help: tr("macOS 只允许系统自己切换能耗模式"),
                    action: { model.openSystemSettings(.battery) }) {
                IconCircle(symbol: energySymbol, active: battery.lowPowerMode || battery.highPowerMode,
                           tint: battery.lowPowerMode ? .yellow : nil)
            } trailing: {
                Image(systemName: "arrow.up.forward.app")
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
            }

            if battery.hasBattery {
                MenuDivider()
                MenuSectionHeader(title: tr("近期 CPU 占用较高"))
                energyApps
            }

            MenuDivider()
            MenuItem(title: battery.hasBattery ? tr("电池设置…") : tr("能耗设置…")) {
                model.openSystemSettings(.battery)
            }
        }
    }

    private var energySymbol: String {
        if model.battery.highPowerMode { return "gauge.with.dots.needle.100percent" }
        return model.battery.lowPowerMode ? "gauge.with.dots.needle.0percent" : "gauge.with.dots.needle.50percent"
    }

    @ViewBuilder
    private var energyApps: some View {
        if let hogs = model.energyHogs {
            if hogs.isEmpty {
                MenuNote(text: tr("最近没有持续占用较高 CPU 的 App"))
            } else {
                ForEach(hogs) { hog in
                    MenuRow(title: hog.name, help: tr("最近平均占用 \(Int(hog.cpu.rounded()))% CPU"),
                            action: { model.activate(hog) }) {
                        if let icon = NSRunningApplication(processIdentifier: hog.pid)?.icon {
                            Image(nsImage: icon)
                                .resizable()
                                .frame(width: 22, height: 22)
                        }
                    }
                }
            }
        } else {
            MenuNote(text: tr("正在统计…"))
        }
    }
}

// MARK: - 声音

/// 音量滑块。拖动时先用本地的值，松手后再跟随系统读数，避免滑块来回跳。
private struct VolumeDetail: View {
    let model: AppModel
    @State private var dragging: Double?

    var body: some View {
        let reading = model.reading(.volume)
        let muted = model.indicatorStates[.muted] == true
        VStack(alignment: .leading, spacing: 0) {
            MenuTitleRow(title: tr("声音")) {
                Text(muted ? tr("静音") : "\(Int(((dragging ?? reading.level) * 100).rounded()))%")
                    .font(.system(size: 13))
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
            }
            HStack(spacing: 8) {
                Image(systemName: "speaker.fill")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                Slider(value: Binding(
                    get: { dragging ?? reading.level },
                    set: { value in
                        dragging = value
                        model.setVolume(value)
                    }
                ), in: 0 ... 1) { editing in
                    if !editing { dragging = nil }
                }
                .controlSize(.small)
                Image(systemName: "speaker.wave.3.fill")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, MenuMetrics.inset)
            .padding(.vertical, 4)
            if let device = reading.rows.first(where: { $0.label == tr("输出设备") })?.value {
                MenuSectionHeader(title: tr("输出"))
                MenuRow(title: device) {
                    IconCircle(symbol: "hifispeaker.fill", active: true)
                }
            }
            MenuDivider()
            MenuItem(title: tr("声音设置…")) { model.openSystemSettings(.sound) }
        }
    }
}

extension View {
    /// macOS 26 起，面板里展开的详情和更新提示各自是一块玻璃，和控制中心展开的模块一样；
    /// 更早的系统上整个面板是一块毛玻璃，这里不加背景。
    @ViewBuilder
    func panelCard() -> some View {
        if #available(macOS 26, *) {
            padding(.vertical, 8)
                .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        } else {
            self
        }
    }
}
