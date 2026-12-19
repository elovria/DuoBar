import Foundation
import Testing
@testable import DuoBar

struct IconMotionTests {
    private func sample(_ vpn: Bool, charging: Bool = false) -> IconState {
        var battery = BatteryInfo.placeholder
        battery.hasBattery = true
        battery.percent = 65
        battery.power = charging ? .charging : .battery
        let part = IconPart(kind: .battery, reading: .battery(battery), tint: battery.tint(chargingGreen: true))
        return IconState(ring: part, center: IconPart(kind: .cpu, reading: .cpu(0.32)),
                         dots: .indicators([.muted, nil, .vpn, .headphones], states: [.vpn: vpn], colorful: true))
    }

    @Test("An indicator change pulses that dot once, without animating continuous CPU readings")
    func isolatedPulse() {
        var m = IconMotion()
        m.update(sample(false), now: 0, animated: true)
        #expect(!m.frame(at: 0).inFlight)
        m.update(sample(true), now: 1, animated: true)
        let f = m.frame(at: 1.1)
        #expect(f.layers.isEmpty)
        #expect(f.scale(at: 2) > 1.2)
        #expect(f.scale(at: 1) == 1)
        #expect(!m.frame(at: 1.25).inFlight)
        var changed = sample(true)
        changed.center = IconPart(kind: .cpu, reading: .cpu(0.63))
        m.update(changed, now: 2, animated: true)
        #expect(!m.frame(at: 2.02).inFlight)
    }

    @Test("Power changes animate the ring only and a reversal starts from visible weights")
    func interrupt() {
        var m = IconMotion()
        let initial = sample(true)
        let charging = sample(true, charging: true)
        m.update(initial, now: 0, animated: true)
        m.update(charging, now: 1, animated: true)
        let before = m.frame(at: 1.08)
        #expect(before.layers.count == 1)
        #expect(before.layers[.ring]?.count == 2)
        m.update(initial, now: 1.08, animated: true)
        let after = m.frame(at: 1.08)
        #expect(before.layers == after.layers && before.pulses == after.pulses)
        #expect(before.plugIn != nil && after.plugIn == nil)
        #expect(!m.frame(at: 1.31).inFlight)
    }

    @Test("A new layout animates parts independently, while reducing motion or peeking is immediate")
    func snapAndStagger() {
        var m = IconMotion()
        m.update(sample(true), now: 0, animated: true)
        let alternate = IconState(ring: IconPart(kind: .cpu, reading: .cpu(0.34)), center: nil, dots: nil)
        m.update(alternate, now: 1, animated: true)
        #expect(m.frame(at: 1.04).layers.count == 3)
        #expect(m.frame(at: 1.16).layers.count == 2)
        #expect(m.frame(at: 1.2).layers.count == 1)
        m.update(sample(true), now: 1.21, animated: false)
        #expect(!m.frame(at: 1.21).inFlight)
        #expect(m.target == sample(true))
    }
}
