import Foundation
import Observation

/// 系统信息里内置电池的健康数据。IOPS 的 Max Capacity 是当前电量的分母，不能当作健康度。
struct BatteryHealth: Equatable, Sendable {
    let maximumCapacity: Int?
    let cycleCount: Int?

    static func read() -> BatteryHealth? {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/sbin/system_profiler")
        process.arguments = ["-json", "-detailLevel", "mini", "-timeout", "4", "SPPowerDataType"]
        let output = Pipe()
        process.standardOutput = output
        process.standardError = FileHandle.nullDevice
        do {
            try process.run()
        } catch {
            return nil
        }
        let data = output.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        guard process.terminationStatus == 0 else { return nil }
        return parse(data)
    }

    static func parse(_ data: Data) -> BatteryHealth? {
        guard let report = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let records = report["SPPowerDataType"] as? [[String: Any]] else { return nil }
        for record in records {
            if let name = record["_name"] as? String, name != "spbattery_information" { continue }
            guard let fields = record["sppower_battery_health_info"] as? [String: Any] else { continue }

            var capacity: Int?
            if let raw = fields["sppower_battery_health_maximum_capacity"] as? String {
                let value = raw.trimmingCharacters(in: .whitespacesAndNewlines)
                if value.last == "%" || value.last == "％",
                   let percent = Int(value.dropLast().trimmingCharacters(in: .whitespaces)),
                   (1...100).contains(percent) {
                    capacity = percent
                }
            }
            var cycles: Int?
            if let number = fields["sppower_battery_cycle_count"] as? NSNumber,
               CFGetTypeID(number) != CFBooleanGetTypeID(), let count = number as? Int, count >= 0 {
                cycles = count
            }
            if capacity != nil || cycles != nil {
                return BatteryHealth(maximumCapacity: capacity, cycleCount: cycles)
            }
        }
        return nil
    }

    var summary: String {
        var parts = [maximumCapacity.map { "\($0)%" } ?? tr("最大容量未知")]
        if let cycleCount { parts.append(tr("循环 \(cycleCount) 次")) }
        return parts.joined(separator: " · ")
    }
}

/// 只在进入电池详情时请求。快速重开共用同一次读取，结果只缓存在内存中。
@MainActor @Observable
final class BatteryHealthMonitor {
    enum State: Equatable {
        case loading, available(BatteryHealth), unavailable

        var text: String {
            switch self {
            case .loading: tr("读取中…")
            case let .available(health): health.summary
            case .unavailable: tr("暂不可用")
            }
        }
    }

    private(set) var state = State.loading
    @ObservationIgnored private var nextRead: ContinuousClock.Instant?
    @ObservationIgnored private var reading = false

    func refreshIfNeeded(at now: ContinuousClock.Instant = .now,
                         read: @escaping @Sendable () -> BatteryHealth? = BatteryHealth.read) async {
        guard !reading else { return }
        if let nextRead, now < nextRead { return }
        reading = true
        if state == .unavailable { state = .loading }
        let result = await Task.detached(priority: .utility, operation: read).value
        state = result.map(State.available) ?? .unavailable
        nextRead = now + .seconds(result == nil ? 60 : 3600)
        reading = false
    }
}
