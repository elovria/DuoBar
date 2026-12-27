import SwiftUI

/// 面板里的 Wi-Fi 菜单，样子和系统菜单栏里的 Wi-Fi 菜单一样，可以代替它。
struct WiFiSection: View {
    let model: AppModel
    @State private var showOthers = false
    @State private var contentHeight: CGFloat = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    // 列表之外还要给标题、开关、错误提示、更新入口及底部按钮留出空间。
    private var listLimit: CGFloat {
        let reserved: CGFloat = 244 + (model.availableUpdate == nil ? 0 : 82)
            + (model.wifiMessage == nil ? 0 : 56)
        return max(100, min(440, model.panelHeightLimit - reserved))
    }

    private var currentSSID: String? {
        model.network.wifiAssociated ? model.network.ssid : nil
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            MenuTitleRow(title: "Wi-Fi") {
                if model.wifiSwitching {
                    ProgressView()
                        .controlSize(.small)
                } else if model.network.wifiPowered {
                    Button {
                        Task { await model.scanWiFi() }
                    } label: {
                        Image(systemName: "arrow.clockwise")
                            .opacity(model.wifiScanning ? 0 : 1)
                            .frame(width: 22, height: 22)
                            .contentShape(Rectangle())
                            .overlay {
                                if model.wifiScanning {
                                    ProgressView().controlSize(.mini).accessibilityHidden(true)
                                }
                            }
                    }
                    .buttonStyle(.borderless)
                    .disabled(model.wifiScanning || model.joiningSSID != nil)
                    .accessibilityIdentifier("wifi.rescan")
                    .accessibilityLabel(model.wifiScanning ? tr("正在搜索网络…") : tr("重新搜索附近的网络"))
                    .help(tr("重新搜索附近的网络"))
                }
                Toggle("Wi-Fi", isOn: Binding(
                    get: { model.network.wifiPowered },
                    set: { model.setWiFiPower($0) }
                ))
                .toggleStyle(.switch)
                .labelsHidden()
                .disabled(model.wifiSwitching || model.joiningSSID != nil)
            }

            if model.network.wifiPowered {
                ScrollViewReader { proxy in
                    ScrollView {
                        VStack(alignment: .leading, spacing: 0) {
                            TrafficChart(history: model.traffic)
                            MenuDivider()
                            networkList
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .onGeometryChange(for: CGFloat.self, of: { ceil($0.size.height) }) {
                            contentHeight = $0
                        }
                    }
                    .scrollBounceBehavior(.basedOnSize)
                    .frame(height: min(listLimit, contentHeight > 0 ? contentHeight : 64))
                    .onChange(of: contentHeight) {
                        if let ssid = model.passwordPromptSSID {
                            proxy.scrollTo(ssid, anchor: .center)
                        }
                    }
                    .task(id: model.passwordPromptSSID) {
                        guard let ssid = model.passwordPromptSSID else { return }
                        if model.wifiNetworks.contains(where: { $0.ssid == ssid && !$0.known }) {
                            showOthers = true
                        }
                        await Task.yield()
                        guard !Task.isCancelled else { return }
                        proxy.scrollTo(ssid, anchor: .center)
                    }
                }
            } else {
                TrafficChart(history: model.traffic)
            }

            if let message = model.wifiMessage {
                MenuNote(text: message, color: .red)
            }

            MenuDivider()
            MenuItem(title: tr("Wi-Fi 设置…")) { model.openWiFiSettings() }
        }
    }

    @ViewBuilder
    private var networkList: some View {
        let current = currentSSID
        let known = model.wifiNetworks.filter { $0.known && $0.ssid != current }
        let others = model.wifiNetworks.filter { !$0.known && $0.ssid != current }

        if needsLocationAccess {
            MenuRow(title: model.ssidAccess == .granted ? tr("重新读取网络名称…") :
                        (model.ssidAccess == .denied ? tr("去开启定位权限…") : tr("显示网络名称…")),
                    subtitle: model.ssidAccess == .granted ? tr("系统暂未返回名称，点此重试") :
                        tr("macOS 只把网络名称提供给有定位权限的 App"),
                    help: tr("DuoBar 只用它显示网络名称，不会读取你的位置。"),
                    action: { model.requestSSIDAccess() }) {
                IconCircle(symbol: "location.fill", active: false)
            }
        }
        if current != nil || !known.isEmpty {
            MenuSectionHeader(title: tr("已知网络"))
            if let current {
                row(currentNetwork(current), connected: true)
            }
            ForEach(known) { row($0, connected: false) }
        } else if model.wifiNetworks.isEmpty && !needsLocationAccess {
            MenuNote(text: model.wifiScanning ? tr("正在搜索网络…") : tr("附近没有找到网络"))
        }

        if !others.isEmpty {
            MenuRow(title: tr("其他网络"), emphasized: false, action: {
                if showOthers, let ssid = model.passwordPromptSSID, others.contains(where: { $0.ssid == ssid }) {
                    model.cancelPassword()
                }
                withAnimation(reduceMotion ? nil : .snappy(duration: 0.18)) { showOthers.toggle() }
            }) {
                EmptyView()
            } trailing: {
                Image(systemName: "chevron.right")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(.secondary)
                    .rotationEffect(.degrees(showOthers ? 90 : 0))
                    .transaction { if reduceMotion { $0.animation = nil } }
            }
            if showOthers {
                ForEach(others) { row($0, connected: false) }
                    .transition(.opacity)
            }
        }
    }

    /// 扫描到了网络却读不到名称：macOS 需要定位权限才给名称。
    private var needsLocationAccess: Bool {
        model.ssidAccess != .granted
            || (model.network.wifiAssociated && currentSSID == nil)
    }

    /// 当前网络：优先用扫描结果（知道是否加密），信号强度用实时读数。
    private func currentNetwork(_ ssid: String) -> WiFiNetwork {
        var network = model.wifiNetworks.first { $0.ssid == ssid }
            ?? WiFiNetwork(ssid: ssid, rssi: -60, secure: false, needsPassword: false, enterprise: false, known: true)
        if let rssi = model.network.rssi { network.rssi = rssi }
        return network
    }

    private func row(_ network: WiFiNetwork, connected: Bool) -> some View {
        let asking = model.passwordPromptSSID == network.ssid
        let joining = model.joiningSSID == network.ssid && !asking
        let busy = model.joiningSSID != nil || model.wifiSwitching
        return VStack(spacing: 0) {
            MenuRow(
                title: network.ssid,
                subtitle: connected ? currentDetail : nil,
                help: helpText(network, connected: connected),
                action: connected || busy ? nil : { model.join(network) }
            ) {
                IconCircle(symbol: "wifi", variable: Double(max(network.level, 1)) / 4, active: connected)
            } trailing: {
                if joining {
                    ProgressView()
                        .controlSize(.mini)
                }
                if network.secure {
                    Image(systemName: "lock.fill")
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                }
            }
            if asking {
                PasswordEntry(model: model)
                    .transition(reduceMotion ? .opacity : .opacity.combined(with: .move(edge: .top)))
            }
        }
        .animation(reduceMotion ? nil : .snappy(duration: 0.18), value: asking)
        .id(network.ssid)
    }

    /// 已连接网络下面的小字：信号和频段。
    private var currentDetail: String? {
        let network = model.network
        let parts = [network.link == .none ? tr("暂无网络路径") : nil, network.signalText, network.band].compactMap { $0 }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    private func helpText(_ network: WiFiNetwork, connected: Bool) -> String {
        if connected { return tr("已连接") }
        if network.enterprise { return tr("企业网络需要在系统设置里用账号加入") }
        return network.known ? tr("切换到这个网络") : tr("加入这个网络")
    }
}

/// 第一次加入加密网络时，在这个网络下面直接输入密码：回车加入，Esc 取消。
/// macOS 不让 App 读取系统保存的 Wi-Fi 密码，所以每个网络需要在 DuoBar 里输一次。
private struct PasswordEntry: View {
    let model: AppModel
    @State private var password = ""
    @State private var remember = true
    @FocusState private var focused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let hint = model.passwordPromptHint {
                Text(hint)
                    .font(.system(size: 11))
                    .foregroundStyle(.red)
            }
            SecureField(tr("密码"), text: $password)
                .textFieldStyle(.roundedBorder)
                .focused($focused)
                .onSubmit(submit)
                .onExitCommand { model.cancelPassword() }
                .help(tr("macOS 不让 App 读取系统保存的 Wi-Fi 密码，所以第一次加入需要在这里输入。"))
            HStack(spacing: 8) {
                Toggle(tr("记住密码"), isOn: $remember)
                    .toggleStyle(.checkbox)
                    .help(tr("密码存进你的钥匙串，下次加入这个网络就不用再输；可以在设置的“通用”里清除。"))
                Spacer(minLength: 4)
                Button(tr("取消")) { model.cancelPassword() }
                Button(tr("加入"), action: submit)
                    .keyboardShortcut(.defaultAction)
                    .disabled(password.isEmpty)
            }
            .controlSize(.small)
        }
        .padding(.leading, MenuMetrics.inset + 35)
        .padding(.trailing, MenuMetrics.inset)
        .padding(.top, 2)
        .padding(.bottom, 8)
        .onAppear { focused = true }
    }

    private func submit() {
        guard !password.isEmpty else { return }
        model.submitPassword(password, remember: remember)
    }
}
