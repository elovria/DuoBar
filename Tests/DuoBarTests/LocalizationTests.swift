import Foundation
import Testing
@testable import DuoBar

struct LocalizationTests {
    @Test(arguments: AppLanguage.allCases.filter { $0 != .system })
    func manualChoiceWins(_ language: AppLanguage) {
        #expect(AppLanguage.resolve(language, preferred: ["zh-Hant-TW", "ja-JP", "en-US"]) == language)
        #expect(AppLanguage.resolve(language, preferred: []) == language)
    }

    @Test(arguments: [
        (["zh-TW"], AppLanguage.traditional), (["zh-HK"], .traditional), (["zh-MO"], .traditional),
        (["zh_Hant_TW"], .traditional), (["ZH-hant"], .traditional), (["zh-Hant-CN"], .traditional),
        (["zh"], .simplified), (["zh-CN"], .simplified), (["zh-SG"], .simplified),
        (["ZH-HANS-TW"], .simplified), (["zh_hans_hk"], .simplified),
        (["en-GB", "zh-TW"], .english), (["fr-FR", "JA_jp", "en-US"], .japanese),
        (["de-DE", "zh-Hans-CN", "ja"], .simplified), (["fr-FR", "ko-KR"], .english), ([], .english)
    ])
    func preferredLanguages(_ tags: [String], _ expected: AppLanguage) {
        #expect(AppLanguage.resolve(.system, preferred: tags) == expected)
    }

    @Test(arguments: [
        (AppLanguage.simplified, "通用", "日常", "82%，正在充电", "循环 108 次"),
        (.traditional, "一般", "日常", "82%，正在充電", "循環 108 次"),
        (.english, "General", "Daily", "82% · Charging", "Cycle count 108"),
        (.japanese, "一般", "日常", "82%・充電中", "充放電回数 108 回")
    ])
    func labelsAndValues(_ language: AppLanguage, _ general: String, _ daily: String, _ charge: String, _ count: String) {
        L10n.$override.withValue(language) {
            #expect(SettingsPage.general.title == general)
            #expect(LayoutScene.daily.displayName == daily)
            var info = BatteryInfo.placeholder
            info.hasBattery = true
            info.percent = 82
            info.power = .charging
            #expect(info.summary(limit: nil) == charge)
            #expect(BatteryHealth(maximumCapacity: 90, cycleCount: 108).summary == "90% · " + count)
            #expect(BatteryInfo.duration(122).contains("2"))
            #expect(UpdateError.badResponse(503).errorDescription?.contains("503") == true)
        }
    }

    @Test func customSceneNamesAreData() throws {
        var book = SceneBook()
        L10n.$override.withValue(.english) {
            #expect(!book.canSave("  daily "))
            book.duplicate(as: "工作 %d")
        }
        let saved = try #require(book.data)
        L10n.$override.withValue(.japanese) {
            let restored = SceneBook(data: saved)
            #expect(restored.current.displayName == "工作 %d")
            #expect(restored.scenes.map(\.id) == book.scenes.map(\.id))
        }
    }

    @Test func resourceParity() throws {
        func table(_ language: AppLanguage, _ file: String) throws -> [String: String] {
            let url = try #require(L10n.resources.url(forResource: language.rawValue, withExtension: "lproj"))
            let data = try Data(contentsOf: url.appendingPathComponent(file + ".strings"))
            return try #require(PropertyListSerialization.propertyList(from: data, format: nil) as? [String: String])
        }
        func formats(_ value: String) -> [String] {
            value.matches(of: /%(?:lld|d|@|%)/).map { String($0.output) }
        }
        for file in ["Localizable", "InfoPlist"] {
            let source = try table(.simplified, file)
            #expect(!source.isEmpty)
            for language in AppLanguage.allCases where language != .system {
                let entries = try table(language, file)
                #expect(entries.keys == source.keys)
                for (key, entry) in entries {
                    #expect(!entry.isEmpty)
                    #expect(formats(entry) == formats(source[key] ?? ""), "\(key) in \(language)")
                }
            }
        }
    }
}
