import AppKit
import SwiftUI

/// 着色用的系统颜色，会随深色/浅色外观自动变化。
enum DuoTint: String, CaseIterable, Sendable {
    case green, yellow, red, orange, blue, purple, teal

    var nsColor: NSColor {
        switch self {
        case .green: .systemGreen
        case .yellow: .systemYellow
        case .red: .systemRed
        case .orange: .systemOrange
        case .blue: .systemBlue
        case .purple: .systemPurple
        case .teal: .systemTeal
        }
    }

    var color: Color { Color(nsColor: nsColor) }
}

/// 底部圆点切到“独立指示灯”后，每个点可以显示的开关状态。
enum IndicatorKind: String, CaseIterable, Identifiable, Sendable {
    case bluetooth, wifi, internet, vpn, hotspot, ethernet
    case headphones, microphone, muted
    case charging, pluggedIn, lowPower, lowBattery
    case externalDisplay, capsLock, memoryPressure, diskLow

    var id: Self { self }

    var title: String {
        switch self {
        case .bluetooth: tr("蓝牙")
        case .wifi: "Wi-Fi"
        case .internet: tr("网络路径")
        case .vpn: "VPN"
        case .hotspot: tr("个人热点")
        case .ethernet: tr("有线网络")
        case .headphones: tr("蓝牙音频")
        case .microphone: tr("麦克风使用中")
        case .muted: tr("静音")
        case .charging: tr("正在充电")
        case .pluggedIn: tr("接着电源")
        case .lowPower: tr("低电量模式")
        case .lowBattery: tr("电量低")
        case .externalDisplay: tr("外接显示器")
        case .capsLock: tr("大写锁定")
        case .memoryPressure: tr("内存紧张")
        case .diskLow: tr("磁盘快满")
        }
    }

    var summary: String {
        switch self {
        case .bluetooth: tr("蓝牙打开时亮。第一次使用时系统会询问蓝牙权限，DuoBar 只读取开关状态。")
        case .wifi: tr("Wi-Fi 打开时亮。")
        case .internet: tr("有可用的网络连接时亮。")
        case .vpn: tr("连着 VPN 时亮。")
        case .hotspot: tr("正在通过 iPhone 个人热点上网时亮。")
        case .ethernet: tr("主要连接是有线网络时亮。")
        case .headphones: tr("声音从蓝牙设备（比如 AirPods）播放时亮。")
        case .microphone: tr("有 App 正在使用麦克风时亮。")
        case .muted: tr("输出设备静音时亮。")
        case .charging: tr("正在充电时亮。")
        case .pluggedIn: tr("接着电源适配器时亮（包括已充满）。")
        case .lowPower: tr("打开低电量模式时亮。")
        case .lowBattery: tr("电量不高于 20% 且没接电源时亮。")
        case .externalDisplay: tr("连接了外接显示器时亮。")
        case .capsLock: tr("大写锁定打开时亮。")
        case .memoryPressure: tr("系统内存压力偏高或紧张时亮。")
        case .diskLow: tr("启动磁盘可用空间少于 10% 时亮。")
        }
    }

    enum Group: CaseIterable {
        case network, sound, power, other

        var title: String {
            switch self {
            case .network: tr("网络")
            case .sound: tr("声音")
            case .power: tr("电源")
            case .other: tr("其他")
            }
        }
    }

    var group: Group {
        switch self {
        case .bluetooth, .wifi, .internet, .vpn, .hotspot, .ethernet: .network
        case .headphones, .microphone, .muted: .sound
        case .charging, .pluggedIn, .lowPower, .lowBattery: .power
        case .externalDisplay, .capsLock, .memoryPressure, .diskLow: .other
        }
    }

    /// nil 表示用自己画的图形（蓝牙标志）。
    var symbol: String? {
        switch self {
        case .bluetooth: nil
        case .wifi: "wifi"
        case .internet: "globe"
        case .vpn: "lock.shield.fill"
        case .hotspot: "personalhotspot"
        case .ethernet: "cable.connector"
        case .headphones: "airpods"
        case .microphone: "mic.fill"
        case .muted: "speaker.slash.fill"
        case .charging: "bolt.fill"
        case .pluggedIn: "powerplug.fill"
        case .lowPower: "leaf.fill"
        case .lowBattery: "battery.25percent"
        case .externalDisplay: "display.2"
        case .capsLock: "capslock.fill"
        case .memoryPressure: "memorychip.fill"
        case .diskLow: "internaldrive.fill"
        }
    }

    /// 打开“指示灯颜色”时，亮起的点用这个颜色；nil 表示跟菜单栏文字同色。
    var tint: DuoTint? {
        switch self {
        case .bluetooth, .wifi, .headphones: .blue
        case .internet, .hotspot, .charging: .green
        case .vpn: .purple
        case .ethernet: .teal
        case .microphone, .memoryPressure: .orange
        case .muted, .lowBattery, .diskLow: .red
        case .lowPower: .yellow
        case .pluggedIn, .externalDisplay, .capsLock: nil
        }
    }

    func stateText(_ on: Bool?) -> String {
        guard let on else { return tr("未知") }
        switch self {
        case .bluetooth, .wifi: return on ? tr("已打开") : tr("已关闭")
        case .internet, .vpn, .ethernet, .headphones, .externalDisplay: return on ? tr("已连接") : tr("未连接")
        case .hotspot, .microphone: return on ? tr("正在使用") : tr("未使用")
        case .muted, .lowPower, .capsLock: return on ? tr("已开启") : tr("未开启")
        case .charging: return on ? tr("是") : tr("否")
        case .pluggedIn: return on ? tr("已接通") : tr("未接通")
        case .lowBattery, .memoryPressure, .diskLow: return on ? tr("是") : tr("正常")
        }
    }

    static let defaultSet: [IndicatorKind?] = [.wifi, .bluetooth, .vpn, .microphone]
}

enum Glyphs {
    /// 蓝牙标志，SF Symbols 里没有，自己画。rect 里按高度居中。
    static func bluetoothRune(in rect: CGRect) -> Path {
        let h = rect.height, cx = rect.midX, cy = rect.midY
        let w = h * 0.26
        var path = Path()
        path.move(to: CGPoint(x: cx - w, y: cy - h * 0.25))
        path.addLine(to: CGPoint(x: cx + w, y: cy + h * 0.25))
        path.addLine(to: CGPoint(x: cx, y: cy + h * 0.5))
        path.addLine(to: CGPoint(x: cx, y: cy - h * 0.5))
        path.addLine(to: CGPoint(x: cx + w, y: cy - h * 0.25))
        path.addLine(to: CGPoint(x: cx - w, y: cy + h * 0.25))
        return path
    }

    /// 从已画的圆点里镂空出指示灯的图形。
    static func indicatorKnockout(_ kind: IndicatorKind, in rect: CGRect) -> DuoMark {
        if let symbol = kind.symbol {
            return .knockoutSymbol(symbol, rect: rect)
        }
        let inner = rect.insetBy(dx: 0, dy: rect.height * 0.04)
        return .knockout(bluetoothRune(in: inner), width: rect.height * 0.13)
    }
}

/// 设置和面板里用的指示灯小图标。
struct IndicatorIcon: View {
    let kind: IndicatorKind
    /// 蓝牙标志的高度；SF Symbols 跟随外面设置的字体大小。
    var size: CGFloat = 14

    var body: some View {
        if let symbol = kind.symbol {
            Image(systemName: symbol)
        } else {
            BluetoothRuneShape()
                .stroke(style: StrokeStyle(lineWidth: size * 0.1, lineCap: .round, lineJoin: .round))
                .frame(width: size * 0.7, height: size)
        }
    }
}

private struct BluetoothRuneShape: Shape {
    func path(in rect: CGRect) -> Path {
        Glyphs.bluetoothRune(in: rect)
    }
}
