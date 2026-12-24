import Foundation
import Observation

/// 仅在进程里保留草稿。交由浏览器打开 GitHub 的新建页面，最终由用户发布。
@MainActor @Observable
final class FeedbackDraft {
    static let issues = URL(string: "https://github.com/\(UpdateChecker.repository)/issues")!
    static let newIssue = issues.appendingPathComponent("new")

    var title = ""
    var message = ""
    var includeVersion = false

    var body: String {
        let content = message
        guard includeVersion else { return content }
        return [content, "DuoBar \(UpdateChecker.currentVersion)"].filter { !$0.isEmpty }.joined(separator: "\n\n")
    }

    var isEmpty: Bool { title.isEmpty && message.isEmpty && !includeVersion }

    struct Destination {
        let url: URL
        let copyText: String?
    }

    var destination: Destination {
        let subject = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let content = body
        var components = URLComponents(url: Self.newIssue, resolvingAgainstBaseURL: false)!
        var items = [URLQueryItem]()
        if !subject.isEmpty { items.append(URLQueryItem(name: "title", value: subject)) }
        if !content.isEmpty { items.append(URLQueryItem(name: "body", value: content)) }
        if items.isEmpty { return Destination(url: Self.newIssue, copyText: nil) }
        components.queryItems = items
        // GitHub 对查询参数中的 + 按空格解码，C++ 等内容要原样保留。
        components.percentEncodedQuery = components.percentEncodedQuery?.replacingOccurrences(of: "+", with: "%2B")
        if let url = components.url, url.absoluteString.utf8.count <= 6000 {
            return Destination(url: url, copyText: nil)
        }
        // 避免超长链接被浏览器或代理拒绝。只有明确选择“复制”后才写入剪贴板。
        let fullText = [subject, content].filter { !$0.isEmpty }.joined(separator: "\n\n")
        return Destination(url: Self.newIssue, copyText: fullText)
    }

    func clear() {
        title = ""
        message = ""
        includeVersion = false
    }
}
