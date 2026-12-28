import Testing
@testable import DuoBar

struct IconVisibilityTests {
    @Test("Independent indicators stay in the bottom slot when dragging either way")
    func fixedIndicatorSlot() {
        let initial = LayoutScene.daily.layout
        for other in [Slot.ring, .center] {
            for (from, to) in [(other, Slot.dots), (.dots, other)] {
                var layout = initial
                let moved = layout.swapAt(from, to)
                #expect(!moved)
                #expect(layout == initial)
            }
        }
    }

    @Test("Moving a metric to an empty slot preserves the dot order after saving")
    func moveMetric() {
        let dots: [IndicatorKind?] = [.muted, nil, .vpn, nil]
        var layout = IconLayout(ring: .metric(.battery), center: nil, dots: .indicators, indicators: dots)
        let moved = layout.swapAt(.ring, .center)
        #expect(moved)
        #expect(layout[.ring] == nil)
        #expect(layout[.center] == .metric(.battery))
        #expect(layout.indicators == dots)
        #expect(IconLayout(storageValue: layout.storageValue) == layout)
    }

    @Test("Dots swap with empty positions and ignore invalid drag indices")
    func moveIndicator() {
        var layout = IconLayout(ring: nil, center: nil, dots: .indicators, indicators: [.muted, nil, .vpn])
        layout.swapIndicators(0, 3)
        #expect(layout.indicators == [nil, nil, .vpn, .muted])
        let moved = layout
        layout.swapIndicators(-1, 3)
        #expect(layout == moved)
        layout.swapIndicators(2, IconLayout.dotCount)
        #expect(layout == moved)
    }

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
