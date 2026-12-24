import Foundation

/// 仅本次运行有效。事件类型不包含网络名、设备名、IP、进程或自由文本。
struct RecentChanges: Equatable, Sendable {
    enum Change: Equatable, Sendable {
        case network(LinkKind, associated: Bool, powered: Bool)
        case power(PowerState)
        case indicator(IndicatorKind, Bool)

        static func path(_ info: NetworkInfo) -> Change {
            // 主路径可用时，后台另一块网卡的关联变化不应被写成新的主路径切换。
            guard info.link == .none else { return .network(info.link, associated: false, powered: true) }
            return .network(.none, associated: info.wifiAssociated,
                            powered: !info.hasWiFiHardware || info.wifiPowered)
        }

        var indicator: IndicatorKind {
            switch self {
            case .network: .internet
            case .power: .pluggedIn
            case let .indicator(kind, _): kind
            }
        }

        var title: String {
            switch self {
            case .network(.wifi, _, _): tr("Wi-Fi 网络路径可用")
            case .network(.hotspot, _, _): tr("已连接个人热点")
            case .network(.ethernet, _, _): tr("已切换到有线网络")
            case .network(.other, _, _): tr("网络路径已恢复")
            case .network(.none, true, _): tr("Wi-Fi 已连上，暂无网络路径")
            case .network(.none, _, false): tr("Wi-Fi 已关闭")
            case .network(.none, _, _): tr("暂无网络路径")
            case .power(.charging): tr("电池开始充电")
            case .power(.pluggedIn): tr("已接电源，未充电")
            case .power(.battery): tr("已切换到电池供电")
            case let .indicator(.headphones, on): on ? tr("已切换到蓝牙音频") : tr("已停止使用蓝牙音频")
            case let .indicator(.muted, on): on ? tr("输出已静音") : tr("输出已取消静音")
            case let .indicator(.microphone, on): on ? tr("麦克风开始使用") : tr("麦克风已停止使用")
            case let .indicator(.vpn, on): on ? tr("VPN 已连接") : tr("VPN 已断开")
            case let .indicator(.memoryPressure, on): on ? tr("内存压力偏高") : tr("内存压力恢复正常")
            case let .indicator(.diskLow, on): on ? tr("磁盘空间不足") : tr("磁盘空间恢复正常")
            case let .indicator(kind, on): "\(kind.title) · \(kind.stateText(on))"
            }
        }
    }

    struct Entry: Equatable, Identifiable, Sendable {
        let id = UUID()
        var change: Change
        var date: Date
    }

    private(set) var entries: [Entry] = []
    private var baseline: [IndicatorKind: Change] = [:]

    /// 每类事件第一次读取仅建立基线。同一状态快速来回变化时只保留最终状态。
    mutating func observe(_ change: Change, now: Date = .now) {
        let key = change.indicator
        guard baseline[key] != change else { return }
        guard baseline.updateValue(change, forKey: key) != nil else { return }
        entries.removeAll { $0.change.indicator == key && abs(now.timeIntervalSince($0.date)) < 3 }
        entries.insert(Entry(change: change, date: now), at: 0)
        if entries.count > 3 { entries.removeLast(entries.count - 3) }
    }

    mutating func resetBaseline(_ kind: IndicatorKind) { baseline[kind] = nil }
    mutating func clear() { entries.removeAll() }
}
