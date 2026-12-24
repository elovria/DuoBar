import Foundation

/// 场景只切换图标的内容。颜色、大小、百分比等偏好始终由所有场景共用。
struct LayoutScene: Identifiable, Equatable, Sendable {
    let id: String
    var name: String
    var layout: IconLayout

    static let daily = LayoutScene(id: "daily", name: "日常", layout: IconLayout(
        ring: .metric(.battery), center: .metric(.network), dots: .indicators,
        indicators: [.muted, .headphones, .vpn, .memoryPressure]))
    static let meeting = LayoutScene(id: "meeting", name: "会议", layout: IconLayout(
        ring: .metric(.battery), center: .metric(.volume), dots: .indicators,
        indicators: [.microphone, .headphones, .muted, .vpn]))
    static let development = LayoutScene(id: "development", name: "开发", layout: IconLayout(
        ring: .metric(.cpu), center: .metric(.throughput), dots: .metric(.network)))
    static let presets = [daily, meeting, development]

    var preset: Self? { Self.presets.first { $0.id == id } }
    // 内置场景只翻译展示名称，存储及用户自定义名称始终保留原值。
    var displayName: String {
        switch id {
        case Self.daily.id: tr("日常")
        case Self.meeting.id: tr("会议")
        case Self.development.id: tr("开发")
        default: name
        }
    }

    var symbol: String {
        switch id {
        case Self.daily.id: "sun.max.fill"
        case Self.meeting.id: "video.fill"
        case Self.development.id: "chevron.left.forwardslash.chevron.right"
        default: "square.stack.3d.up.fill"
        }
    }
}

extension IconLayout {
    /// 临时查看的默认组合。无需修改当前场景，也不会申请新权限。
    static let quickLook = IconLayout(ring: .metric(.cpu), center: .metric(.throughput), dots: .metric(.memory))

    var summary: String {
        Slot.allCases.compactMap { slot -> String? in
            switch self[slot] {
            case .indicators: tr("指示灯")
            case .metric(.network) where slot == .dots: tr("网络信号")
            case let .metric(kind): kind.shortTitle
            case nil: nil
            }
        }.joined(separator: " · ")
    }
}

struct SceneBook: Equatable, Sendable {
    private(set) var scenes: [LayoutScene]
    private(set) var manualID: String
    private(set) var trigger: String?
    private var manualOverride = false

    /// 使用既有布局编码。单个损坏的自定义场景不会影响其他场景。
    private struct Saved: Codable {
        struct Row: Codable {
            var id: String
            var name: String
            var content: String
        }

        var selected: String
        var rows: [Row]
    }

    init(data: Data? = nil, legacy: IconLayout? = nil) {
        var rows = LayoutScene.presets
        if let legacy { rows[0].layout = legacy }
        let saved = data.flatMap { try? JSONDecoder().decode(Saved.self, from: $0) }
        for entry in saved?.rows ?? [] {
            guard let layout = IconLayout(storageValue: entry.content) else { continue }
            if let i = rows.firstIndex(where: { $0.id == entry.id }) {
                rows[i].layout = layout
            } else if UUID(uuidString: entry.id) != nil, let name = Self.validName(entry.name, in: rows) {
                rows.append(LayoutScene(id: entry.id, name: name, layout: layout))
            }
        }
        scenes = rows
        manualID = rows.first { $0.id == saved?.selected }?.id ?? LayoutScene.daily.id
    }

    var data: Data? {
        let rows = scenes.map { Saved.Row(id: $0.id, name: $0.name, content: $0.layout.storageValue) }
        return try? JSONEncoder().encode(Saved(selected: manualID, rows: rows))
    }

    var automatic: Bool { trigger != nil && !manualOverride }
    var manual: LayoutScene { scene(manualID) ?? scenes[0] }
    var current: LayoutScene { automatic ? (scene(trigger) ?? manual) : manual }

    func scene(_ id: String?) -> LayoutScene? { scenes.first { $0.id == id } }

    /// 麦克风优先。用户手动选择后，直到触发条件改变都不抢回控制权。
    mutating func updateTrigger(microphone: Bool, externalScreen: Bool) {
        let next = microphone ? LayoutScene.meeting.id : (externalScreen ? LayoutScene.development.id : nil)
        guard trigger != next else { return }
        trigger = next
        manualOverride = false
    }

    mutating func choose(_ id: String) {
        guard scene(id) != nil else { return }
        manualID = id
        manualOverride = trigger != nil
    }

    mutating func edit(_ layout: IconLayout) {
        guard let i = scenes.firstIndex(where: { $0.id == current.id }),
              IconLayout(storageValue: layout.storageValue) == layout else { return }
        scenes[i].layout = layout
    }

    private static func validName(_ text: String, in scenes: [LayoutScene]) -> String? {
        let name = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard (1...12).contains(name.count),
              name.rangeOfCharacter(from: .controlCharacters) == nil,
              !scenes.contains(where: { $0.name.localizedCaseInsensitiveCompare(name) == .orderedSame })
        else { return nil }
        return name
    }

    func canSave(_ text: String) -> Bool {
        guard let name = Self.validName(text, in: scenes) else { return false }
        return !LayoutScene.presets.contains { $0.displayName.localizedCaseInsensitiveCompare(name) == .orderedSame }
    }

    mutating func duplicate(as name: String) {
        guard canSave(name), let name = Self.validName(name, in: scenes) else { return }
        let new = LayoutScene(id: UUID().uuidString, name: name, layout: current.layout)
        scenes.append(new)
        choose(new.id)
    }

    mutating func remove(_ id: String) {
        guard let row = scene(id), row.preset == nil else { return }
        scenes.removeAll { $0.id == id }
        if manualID == id { manualID = LayoutScene.daily.id }
    }

    mutating func restorePreset(_ id: String) {
        guard let preset = scene(id)?.preset, let i = scenes.firstIndex(where: { $0.id == id }) else { return }
        scenes[i] = preset
    }
}
