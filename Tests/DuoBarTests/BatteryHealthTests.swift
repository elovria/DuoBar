import Foundation
import Testing
@testable import DuoBar

struct BatteryHealthTests {
    private func parse(_ json: String) -> BatteryHealth? {
        BatteryHealth.parse(Data(json.utf8))
    }

    private func report(capacity: String? = nil, cycles: String? = nil) -> String {
        var fields: [String] = []
        if let capacity { fields.append(#""sppower_battery_health_maximum_capacity":"\#(capacity)""#) }
        if let cycles { fields.append(#""sppower_battery_cycle_count":\#(cycles)"#) }
        return #"{"SPPowerDataType":[{"_name":"spbattery_information","sppower_battery_health_info":{\#(fields.joined(separator: ","))}}]}"#
    }

    @Test("Health uses maximum capacity and preserves a new battery's zero cycles")
    func normalAndNew() throws {
        let health = try #require(parse(report(capacity: "87%", cycles: "123")))
        #expect(health.maximumCapacity == 87)
        #expect(health.cycleCount == 123)
        #expect(L10n.$override.withValue(.simplified) { health.summary == "87% · 循环 123 次" })
        let full = try #require(parse(report(capacity: "100%", cycles: "0")))
        #expect(full.maximumCapacity == 100)
        #expect(full.cycleCount == 0)
        #expect(parse(report(capacity: " 95 ％ "))?.summary == "95%")
    }

    @Test("Ignore current charge and unrelated devices, accept an unnamed health record")
    func onlyHealthRecord() {
        let json = #"""
        {"SPPowerDataType":[
          {"_name":"spbattery_information","sppower_battery_charge_info":{"sppower_battery_current_charge":50}},
          {"_name":"other_record","sppower_battery_health_info":{"sppower_battery_cycle_count":9}},
          {"sppower_battery_health_info":{"sppower_battery_health_maximum_capacity":"64%","sppower_battery_cycle_count":55}}
        ]}
        """#
        #expect(parse(json) == BatteryHealth(maximumCapacity: 64, cycleCount: 55))
        #expect(parse(#"{"SPPowerDataType":[{"sppower_battery_charge_info":{"sppower_battery_current_charge":77}}]}"#) == nil)
    }

    @Test(arguments: ["0%", "101%", "-5%", "abc", "", "87", "88%%", "1.5%"])
    func invalidCapacityKeepsCycleCount(_ capacity: String) {
        let health = parse(report(capacity: capacity, cycles: "42"))
        #expect(health == BatteryHealth(maximumCapacity: nil, cycleCount: 42))
        #expect(L10n.$override.withValue(.simplified) { health?.summary == "最大容量未知 · 循环 42 次" })
        #expect(parse(report(capacity: capacity)) == nil)
    }

    @Test(arguments: ["-1", #""abc""#, "3.5", "null", "true", "false", "[]"])
    func invalidCycleCountKeepsCapacity(_ cycles: String) {
        #expect(parse(report(capacity: "80%", cycles: cycles)) == BatteryHealth(maximumCapacity: 80, cycleCount: nil))
        #expect(parse(report(capacity: "0%", cycles: cycles)) == nil)
    }

    @Test(arguments: ["", "{}", "{not json", "[]", #"{"SPPowerDataType":[]}"#])
    func emptyOrCorruptInput(_ json: String) {
        #expect(parse(json) == nil)
    }

    @MainActor
    @Test("Opening details reuses a reading for one hour and retries unavailable data after one minute")
    func cache() async {
        let monitor = BatteryHealthMonitor()
        let now = ContinuousClock.now
        let sample = BatteryHealth(maximumCapacity: 95, cycleCount: 4)
        #expect(monitor.state == .loading)
        await monitor.refreshIfNeeded(at: now) { nil }
        #expect(monitor.state == .unavailable)
        await monitor.refreshIfNeeded(at: now + .seconds(59)) { sample }
        #expect(monitor.state == .unavailable)
        await monitor.refreshIfNeeded(at: now + .seconds(60)) { sample }
        #expect(monitor.state == .available(sample))
        await monitor.refreshIfNeeded(at: now + .seconds(3659)) { nil }
        #expect(monitor.state == .available(sample))
        await monitor.refreshIfNeeded(at: now + .seconds(3660)) { nil }
        #expect(monitor.state == .unavailable)
    }
}
