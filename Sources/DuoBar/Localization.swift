import Foundation
import os

enum AppLanguage: String, CaseIterable, Sendable {
    case system
    case simplified = "zh-Hans"
    case traditional = "zh-Hant"
    case english = "en"
    case japanese = "ja"

    static let preferenceKey = "appLanguage"

    static func load(from defaults: UserDefaults) -> Self {
        Self(rawValue: defaults.string(forKey: preferenceKey) ?? "") ?? .system
    }

    var title: String {
        switch self {
        case .system: tr("跟随系统")
        case .simplified: "简体中文"
        case .traditional: "繁體中文"
        case .english: "English"
        case .japanese: "日本語"
        }
    }

    static func resolve(_ choice: Self, preferred: [String] = Locale.preferredLanguages) -> Self {
        if choice != .system { return choice }
        for tag in preferred {
            let parts = tag.lowercased().split { $0 == "-" || $0 == "_" }
            switch parts.first {
            case "zh":
                if parts.contains("hans") { return .simplified }
                if parts.contains("hant") { return .traditional }
                return parts.dropFirst().first.map { ["tw", "hk", "mo"].contains($0) } == true
                    ? .traditional : .simplified
            case "en": return .english
            case "ja": return .japanese
            default: continue
            }
        }
        return .english
    }

    var locale: Locale { Locale(identifier: Self.resolve(self).rawValue) }
}

enum L10n {
    // SwiftPM 运行时使用资源包。签名的 .app 把本地化资源放在主包，系统也能读取权限文案。
    static let resources: Bundle = {
        if Bundle.main.url(forResource: "zh-Hans", withExtension: "lproj") != nil {
            return .main
        }
        return .module
    }()

    private static let bundles: [AppLanguage: Bundle] = {
        var result = [AppLanguage: Bundle]()
        for option in AppLanguage.allCases where option != .system {
            if let url = resources.url(forResource: option.rawValue, withExtension: "lproj")
                ?? resources.url(forResource: option.rawValue.lowercased(), withExtension: "lproj") {
                result[option] = Bundle(url: url)
            }
        }
        return result
    }()

    // 后台采样和更新检查也会生成文字。切换语言时只更新本应用，不写入 AppleLanguages。
    private static let selection = OSAllocatedUnfairLock(
        initialState: AppLanguage.resolve(.load(from: .standard))
    )
    @TaskLocal static var override: AppLanguage?
    static var current: AppLanguage { override ?? selection.withLock { $0 } }
    static var locale: Locale { current.locale }
    static var listSeparator: String { current == .english ? ", " : "、" }

    @MainActor static func select(_ choice: AppLanguage) {
        let language = AppLanguage.resolve(choice)
        selection.withLock { $0 = language }
    }

    static func translate(_ message: String.LocalizationValue, in language: AppLanguage) -> String {
        String(localized: message, bundle: bundles[language] ?? resources, locale: language.locale)
    }
}

func tr(_ message: String.LocalizationValue) -> String {
    L10n.translate(message, in: L10n.current)
}
