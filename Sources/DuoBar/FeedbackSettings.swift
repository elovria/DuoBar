import SwiftUI

struct FeedbackSettingsPage: View {
    @Bindable var draft: FeedbackDraft
    @State private var failed = false
    @State private var confirmClear = false

    var body: some View {
        let destination = draft.destination
        Section {
            LabeledContent {
                Link(tr("查看已有问题"), destination: FeedbackDraft.issues)
            } label: {
                Label("GitHub Issues", systemImage: "bubble.left.and.bubble.right")
                Text(UpdateChecker.repository)
            }
        } footer: {
            SectionNote(tr("反馈将在 GitHub 上公开。请勿填写密码、网络名称或个人信息。"))
        }

        Section {
            TextField(tr("标题"), text: $draft.title, prompt: Text(tr("简要描述问题或建议")))
                .accessibilityIdentifier("feedback.title")
            TextEditor(text: $draft.message)
                .font(.body)
                .scrollContentBackground(.hidden)
                .frame(minHeight: 130)
                .accessibilityLabel(tr("反馈内容"))
                .accessibilityIdentifier("feedback.message")
                .overlay(alignment: .topLeading) {
                    if draft.message.isEmpty {
                        Text(tr("你做了什么？结果和预期有什么不同？也可以写下改进建议。"))
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, 5)
                            .allowsHitTesting(false)
                            .accessibilityHidden(true)
                    }
                }
            Toggle(tr("附上 DuoBar 版本号"), isOn: $draft.includeVersion)
            HStack {
                Button(tr("清空草稿")) { confirmClear = true }
                    .disabled(draft.isEmpty)
                    .confirmationDialog(tr("清空这份反馈草稿？"), isPresented: $confirmClear) {
                        Button(tr("清空"), role: .destructive) { draft.clear() }
                        Button(tr("取消"), role: .cancel) { }
                    }
                Spacer()
                Button {
                    if let text = destination.copyText {
                        NSPasteboard.general.clearContents()
                        guard NSPasteboard.general.setString(text, forType: .string) else {
                            failed = true
                            return
                        }
                    }
                    failed = !NSWorkspace.shared.open(destination.url)
                } label: {
                    Label(destination.copyText == nil ? tr("在 GitHub 上继续") : tr("复制草稿并打开 GitHub"),
                          systemImage: "arrow.up.right.square")
                }
                .buttonStyle(.borderedProminent)
                .accessibilityIdentifier("feedback.openGitHub")
            }
        } header: {
            Text(tr("新建 Issue"))
        } footer: {
            VStack(alignment: .leading, spacing: 6) {
                SectionNote(destination.copyText == nil
                    ? tr("打开浏览器时，草稿会通过网址传给 GitHub，可能留在浏览记录中。登录后核对内容，再决定是否发布。")
                    : tr("草稿较长。点击上方按钮复制全文，在 GitHub 页面粘贴并确认发布。"))
                if failed {
                    Text(tr("无法打开或复制，请手动复制草稿并前往 GitHub。"))
                        .foregroundStyle(.red)
                }
            }
        }
    }
}
