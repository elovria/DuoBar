import Foundation
import Testing
@testable import DuoBar

struct SceneTests {
    @Test("A 1.4 layout becomes the daily scene, including holes and duplicated indicators")
    func importAndEdit() throws {
        let old = IconLayout(ring: .metric(.disk), center: nil, dots: .indicators,
                             indicators: [nil, .muted, nil, .muted])
        var book = SceneBook(legacy: old)
        #expect(book.current.layout == old)
        book.choose(LayoutScene.meeting.id)
        book.edit(.quickLook)
        book.choose(LayoutScene.daily.id)
        #expect(book.current.layout == old)
        let stored = try #require(book.data)
        #expect(SceneBook(data: stored) == book)
        #expect(SceneBook(data: Data([0xff]), legacy: old).manual.layout == old)
    }

    @Test("Scene names and layouts survive a restart, and removing one never removes a preset")
    func customScenes() throws {
        var book = SceneBook()
        #expect(!book.canSave(" 日常 "))
        #expect(!book.canSave("  "))
        #expect(!book.canSave("A\nB"))
        #expect(!book.canSave(String(repeating: "字", count: 13)))
        book.duplicate(as: "  写作  ")
        #expect(book.current.name == "写作")
        let id = book.current.id
        book.edit(.standard)
        book = SceneBook(data: book.data)
        #expect(book.manual.id == id)
        #expect(book.manual.layout == .standard)
        book.remove(id)
        book.remove(LayoutScene.daily.id)
        #expect(book.current == .daily)
        #expect(book.scenes == LayoutScene.presets)
    }

    @Test("Automatic scenes respect manual changes, priority and the last manual scene")
    func manualWins() throws {
        var book = SceneBook()
        book.updateTrigger(microphone: false, externalScreen: true)
        #expect(book.current == .development)
        book.updateTrigger(microphone: true, externalScreen: true)
        #expect(book.current == .meeting)
        #expect(book.automatic)
        #expect(SceneBook(data: book.data).current == .daily)
        book.choose(LayoutScene.development.id)
        book.updateTrigger(microphone: true, externalScreen: true)
        #expect(!book.automatic)
        #expect(book.current == .development)
        book.updateTrigger(microphone: false, externalScreen: false)
        #expect(book.current == .development)
        book.updateTrigger(microphone: true, externalScreen: false)
        #expect(book.current == .meeting)
        book.updateTrigger(microphone: false, externalScreen: false)
        #expect(book.current == .development)
    }

    @Test("Option preview and display limits never overwrite the saved layout or size")
    @MainActor func optionAndFit() throws {
        let suite = "DuoBar.Tests." + UUID().uuidString
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        defaults.set(IconLayout.standard.storageValue, forKey: "layout")
        defaults.set(1.4, forKey: "iconScale")
        let model = AppModel(defaults: defaults)
        #expect(!model.meetingOnMic && !model.developOnDisplay)
        #expect(model.layout == .standard)
        model.setPeek(true)
        #expect(model.menuLayout == .quickLook)
        #expect(model.layout == .standard)
        model.peekSceneID = LayoutScene.meeting.id
        #expect(model.menuLayout == LayoutScene.meeting.layout)
        model.enablePeek = false
        #expect(model.menuLayout == .standard)
        #expect(defaults.string(forKey: "layout") == IconLayout.standard.storageValue)
        model.updateMenuBarHeight(24)
        #expect(model.effectiveIconScale == 1.2)
        #expect(model.iconScale == 1.4)
        #expect(defaults.double(forKey: "iconScale") == 1.4)
        model.fitMenuBar = false
        #expect(model.effectiveIconScale == 1.4)
        model.fitMenuBar = true
        model.updateMenuBarHeight(33)
        #expect(model.effectiveIconScale == 1.4)
        model.updateMenuBarHeight(nil)
        #expect(model.effectiveIconScale == 1.4)
        model.chooseScene(LayoutScene.meeting.id)
        model.undoScene()
        #expect(model.layout == .standard)
        model.saveScene(as: "阅读")
        let custom = model.sceneBook.current.id
        model.removeScene(custom)
        model.undoScene()
        let nextLaunch = AppModel(defaults: defaults)
        #expect(nextLaunch.sceneBook.current.id == custom)
        #expect(nextLaunch.recent.entries.isEmpty)
    }

    @Test("Wi-Fi quick toggles require both explicit opt-in and visible controls")
    @MainActor func guardQuickPower() throws {
        let suite = "DuoBar.Tests." + UUID().uuidString
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        var wifi = NetworkInfo.placeholder
        wifi.hasWiFiHardware = true
        wifi.link = .wifi
        let model = AppModel(initialNetwork: wifi, defaults: defaults)
        #expect(!model.canToggleWiFiFromIcon)
        model.quickWiFiToggle = true
        #expect(model.canToggleWiFiFromIcon)
        model.showWiFiControls = false
        #expect(!model.canToggleWiFiFromIcon)
        wifi.link = .ethernet
        model.showWiFiControls = true
        #expect(!AppModel(initialNetwork: wifi, defaults: defaults).canToggleWiFiFromIcon)
    }

    @Test("History reflects the primary route, without recording SSIDs or incidental Wi-Fi changes")
    func routePrivacy() {
        var info = NetworkInfo.placeholder
        info.link = .ethernet
        info.hasWiFiHardware = true
        let wired = RecentChanges.Change.path(info)
        info.wifiPowered = true
        info.wifiAssociated = true
        info.ssid = "Private Wi-Fi"
        #expect(RecentChanges.Change.path(info) == wired)
        info.link = .none
        let noPath = RecentChanges.Change.path(info)
        #expect(L10n.$override.withValue(.simplified) { noPath.title.contains("暂无网络路径") })
        #expect(!String(describing: noPath).contains("Private Wi-Fi"))
        #expect(L10n.$override.withValue(.simplified) { RecentChanges.Change.path(.placeholder).title == "暂无网络路径" })
    }

    @Test("Initial readings, repeated samples and quick fluctuations do not flood history")
    func history() {
        var log = RecentChanges()
        let start = Date(timeIntervalSince1970: 100)
        for kind in [IndicatorKind.vpn, .muted, .headphones, .microphone] {
            log.observe(.indicator(kind, false), now: start)
        }
        #expect(log.entries.isEmpty)
        log.observe(.indicator(.muted, true), now: start)
        log.observe(.indicator(.vpn, true), now: start)
        log.observe(.indicator(.vpn, false), now: start + 1)
        log.observe(.indicator(.vpn, false), now: start + 2)
        #expect(log.entries.count == 2)
        #expect(L10n.$override.withValue(.simplified) { log.entries.first?.change.title == "VPN 已断开" })
        log.observe(.indicator(.headphones, true), now: start + 4)
        log.observe(.indicator(.microphone, true), now: start + 5)
        #expect(log.entries.count == 3)
        #expect(log.entries.last?.change == .indicator(.vpn, false))
        log.clear()
        log.observe(.indicator(.microphone, true), now: start + 6)
        #expect(log.entries.isEmpty)
        log.resetBaseline(.microphone)
        log.observe(.indicator(.microphone, false), now: start + 8)
        #expect(log.entries.isEmpty)
    }
}
