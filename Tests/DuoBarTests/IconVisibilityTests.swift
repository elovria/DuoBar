import Testing
@testable import DuoBar

struct IconVisibilityTests {
    @Test("Clearing the last indicator cannot leave the menu bar blank")
    func keepLastVisibleDot() {
        var layout = IconLayout(ring: nil, center: nil, dots: .indicators, indicators: [.muted])
        layout.setIndicator(nil, at: 0)
        #expect(layout.indicators[0] == .muted)
        #expect(IconLayout(storageValue: layout.storageValue) == layout)
    }

    @Test("An empty indicator row does not count as a visible slot")
    func keepLastMetric() {
        var layout = IconLayout(ring: .metric(.battery), center: nil, dots: .indicators, indicators: [])
        #expect(!layout.canClear(.ring))
        let removed = layout.set(nil, at: .ring)
        #expect(!removed)
        #expect(layout.metric(at: .ring) == .battery)
    }

    @Test("Cannot replace the only meter with four empty indicators")
    func keepOnlyMeter() {
        var layout = IconLayout(ring: nil, center: nil, dots: .metric(.cpu), indicators: [])
        let changed = layout.set(.indicators, at: .dots)
        #expect(!changed)
        #expect(layout.metric(at: .dots) == .cpu)
        layout.setIndicator(.muted, at: 1)
        let withLight = layout.set(.indicators, at: .dots)
        #expect(withLight)
    }

    @Test("Blank stored layouts fall back to the standard icon")
    func recoverStoredLayout() {
        let value = "none,none,indicators;none,none,none,none"
        #expect(IconLayout(storageValue: value) == nil)
        #expect((IconLayout(storageValue: value) ?? .standard) == .standard)
    }

    @Test("Empty indicators remain editable when another slot is visible")
    func allowEmptyBankWithRing() {
        var layout = IconLayout(ring: .metric(.battery), center: nil, dots: .indicators, indicators: [.muted])
        layout.setIndicator(nil, at: 0)
        #expect(layout.activeIndicators.isEmpty)
        #expect(IconLayout(storageValue: layout.storageValue) == layout)
        layout.setIndicator(.vpn, at: 1)
        #expect(layout.canClear(.ring))
        let removed = layout.set(nil, at: .ring)
        #expect(removed)
        #expect(layout.activeIndicators == [.vpn])
    }
}
