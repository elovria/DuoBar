import Foundation
import Testing
@testable import DuoBar

struct ThroughputTests {
    private func frame(_ entries: [String: (UInt64, UInt64)]) -> [String: ThroughputSampler.Counters] {
        entries.mapValues { .init(received: $0.0, sent: $0.1) }
    }

    @Test func fractionalInterval() {
        var sampler = ThroughputSampler()
        #expect(sampler.sample(frame(["en0": (1_000, 200)]), at: 10) == nil)
        let rate = sampler.sample(frame(["en0": (1_600, 500)]), at: 12.5)
        #expect(rate == ThroughputSample(upload: 120, download: 240))
    }

    @Test("An adapter joining with prior traffic cannot create a spike or hide traffic on another adapter")
    func addedAndRemovedInterfaces() {
        var sampler = ThroughputSampler()
        _ = sampler.sample(frame(["en0": (1_000, 100), "en1": (2_000, 20_000)]), at: 0)
        let next = frame(["en0": (1_400, 140), "en2": (9_000, 9_000)])
        let rate = sampler.sample(next, at: 2)
        #expect(rate == ThroughputSample(upload: 20, download: 200))
        let replacement = sampler.sample(frame(["en3": (40_000, 70_000)]), at: 4)
        #expect(replacement == ThroughputSample(upload: 0, download: 0))
    }

    @Test func resetIsPerInterfaceAndDirection() {
        var sampler = ThroughputSampler()
        _ = sampler.sample(frame(["en0": (1_000, 500), "en1": (1_000, 100)]), at: 0)
        let next = frame(["en0": (1_200, 100), "en1": (1_100, 500)])
        let rate = sampler.sample(next, at: 2)
        #expect(rate == ThroughputSample(upload: 200, download: 150))
    }

    @Test(arguments: [0.0, -1, 8.1, 3_600])
    func invalidIntervalsRebuildBaseline(_ interval: TimeInterval) {
        var sampler = ThroughputSampler()
        _ = sampler.sample(frame(["en0": (1_000, 100)]), at: 10)
        #expect(sampler.sample(frame(["en0": (1_500, 150)]), at: 10 + interval) == nil)
        let rate = sampler.sample(frame(["en0": (1_900, 170)]), at: 12 + interval)
        #expect(rate == ThroughputSample(upload: 10, download: 200))
    }

    @Test func chartTracksTimeAndPrunesOldSamples() throws {
        var history = ThroughputHistory()
        #expect(history.nearest(to: 0.5) == nil)
        for time in [0.0, 1, 3, 60] {
            history.append(ThroughputSample(upload: 0, download: time), at: time)
        }
        #expect(history.duration == 60)
        #expect(history.fraction(of: history.points[2]) == 0.05)
        #expect(history.nearest(to: 0.2)?.time == 3)
        #expect(history.nearest(to: 0.99)?.time == 60)
        history.append(.init(upload: 150, download: 0), at: 62)
        #expect(history.points.map(\.time) == [3, 60, 62])
        #expect(history.latest?.upload == 150)
        history.append(.init(upload: 0, download: 0), at: 2)
        #expect(history.duration == 0)
        let only = try #require(history.nearest(to: 0))
        #expect(history.fraction(of: only) == 1)
    }

    @MainActor @Test func trafficSourceFollowsVisibleContent() throws {
        let suite = "DuoBar.Tests." + UUID().uuidString
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let model = AppModel(defaults: defaults)
        #expect(!model.neededSources.contains(.throughput))
        model.panelVisible = true
        model.panelShowsTraffic = true
        #expect(model.neededSources.contains(.throughput))
        #expect(!model.wifiDetailVisible && !model.wifiScanning)
        model.panelShowsTraffic = false
        #expect(!model.neededSources.contains(.throughput))
        model.panelShowsTraffic = true
        model.panelVisible = false
        #expect(!model.neededSources.contains(.throughput))
        model.setPeek(true)
        #expect(model.neededSources.contains(.throughput))
        model.setPeek(false)
        #expect(!model.neededSources.contains(.throughput))
        model.chooseScene(LayoutScene.development.id)
        model.panelVisible = true
        model.panelShowsTraffic = true
        model.panelVisible = false
        #expect(model.neededSources.contains(.throughput))
    }

    @Test func wiredPrimaryDoesNotMaskWiFiSignal() {
        var info = NetworkInfo.placeholder
        info.link = .ethernet
        info.wifiAssociated = true
        info.rssi = -81
        #expect(info.signalLevel == 4)
        #expect(info.wifiSignalLevel == 1)
        #expect(L10n.$override.withValue(.simplified) { info.signalText == "较弱 · -81 dBm" })
    }

    @MainActor @Test func constantSpeedsAdvanceTimeWithoutRedrawingUnrelatedIcons() throws {
        let suite = "DuoBar.Tests." + UUID().uuidString
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let model = AppModel(defaults: defaults)
        var changes = 0
        model.onIconChange = { changes += 1 }
        for second in 0...3 {
            let data = frame(["en0": (UInt64(second * 100), 0)])
            let ready = model.sampleThroughput(data, at: Double(second))
            #expect(ready == (second != 0))
        }
        #expect(model.traffic.points.count == 3)
        #expect(model.reading(.throughput).value == "100 B/s")
        #expect(changes == 0)
        model.chooseScene(LayoutScene.development.id)
        changes = 0
        model.sampleThroughput(frame(["en0": (400, 0)]), at: 4)
        #expect(changes == 0)
        model.sampleThroughput(frame(["en0": (800, 0)]), at: 5)
        #expect(changes == 1)
        model.sampleThroughput(frame(["en0": (1_000, 0)]), at: 30)
        #expect(model.traffic.points.isEmpty)
        #expect(model.reading(.throughput).value == "…")
        model.sampleThroughput(nil, at: 31)
        #expect(model.reading(.throughput).value == "—")
        #expect(!model.sampleThroughput(frame(["en0": (2_000, 0)]), at: 32))
    }
}
