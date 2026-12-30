import AppKit
import Combine
import SwiftUI

private let popupRelativeFormatter: RelativeDateTimeFormatter = {
  let formatter = RelativeDateTimeFormatter()
  formatter.unitsStyle = .short
  return formatter
}()

final class DecisionDraftState: ObservableObject {
  @Published var selectedChoices: [Int: String]
  @Published var freeformText: String = ""
  @Published var isSubmitting: Bool = false
  @Published var submitError: String?

  init(initialSelections: [Int: String] = [:]) {
    self.selectedChoices = initialSelections
  }

  func toggleChoice(promptIndex: Int, label: String) {
    if selectedChoices[promptIndex] == label {
      selectedChoices.removeValue(forKey: promptIndex)
    } else {
      selectedChoices[promptIndex] = label
    }
  }

  func composedReply(for item: HudItem) -> String {
    composeDecisionReply(
      prompts: item.itemQuestion?.prompts ?? [],
      selections: selectedChoices,
      freeform: freeformText
    )
  }

  func canSubmit(for item: HudItem) -> Bool {
    !isSubmitting && !composedReply(for: item).isEmpty
  }
}

private final class DecisionPanel: NSPanel {
  override var canBecomeKey: Bool { true }
  override var canBecomeMain: Bool { true }
}

final class DecisionWindowController {
  private var panel: DecisionPanel?

  func show(item: HudItem, model: MenuBarModel, initialSelections: [Int: String] = [:]) {
    close()

    let draft = DecisionDraftState(initialSelections: initialSelections)
    let panel = DecisionPanel(
      contentRect: NSRect(x: 0, y: 0, width: 560, height: 600),
      styleMask: [.titled, .closable, .fullSizeContentView, .resizable],
      backing: .buffered,
      defer: false
    )
    panel.title = item.title
    panel.titleVisibility = .hidden
    panel.titlebarAppearsTransparent = true
    panel.isMovableByWindowBackground = true
    panel.isFloatingPanel = true
    panel.level = .floating
    panel.collectionBehavior = [.moveToActiveSpace, .fullScreenAuxiliary]
    panel.isOpaque = false
    panel.backgroundColor = .clear
    panel.minSize = NSSize(width: 480, height: 400)
    panel.isReleasedWhenClosed = false

    let rootView = DecisionPopupView(
      item: item,
      model: model,
      draft: draft,
      useScrollView: true,
      showTrafficLightInset: true,
      onClose: { [weak self] in
        self?.close()
      }
    )
    panel.contentView = NSHostingView(rootView: rootView)

    if let screen = NSScreen.main ?? NSScreen.screens.first {
      let frame = screen.visibleFrame
      let x = frame.midX - panel.frame.width * 0.5
      let y = frame.midY - panel.frame.height * 0.5 + 36
      panel.setFrameOrigin(NSPoint(x: x, y: max(frame.minY + 24, y)))
    } else {
      panel.center()
    }

    self.panel = panel
    NSApp.activate(ignoringOtherApps: true)
    panel.makeKeyAndOrderFront(nil)
  }

  func close() {
    panel?.close()
    panel = nil
  }
}

private struct MacVibrancyBackground: NSViewRepresentable {
  let isDark: Bool

  func makeNSView(context: Context) -> NSVisualEffectView {
    let view = NSVisualEffectView()
    view.material = .popover
    view.blendingMode = .behindWindow
    view.state = .active
    view.appearance = NSAppearance(named: isDark ? .darkAqua : .aqua)
    return view
  }

  func updateNSView(_ nsView: NSVisualEffectView, context: Context) {
    nsView.appearance = NSAppearance(named: isDark ? .darkAqua : .aqua)
  }
}

struct DecisionPopupView: View {
  let item: HudItem
  @ObservedObject var model: MenuBarModel
  @ObservedObject var draft: DecisionDraftState
  var useScrollView: Bool = true
  var useVibrancy: Bool = true
  var showTrafficLightInset: Bool = false
  let onClose: () -> Void

  @Environment(\.colorScheme) private var systemScheme
  @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

  private var resolvedScheme: ColorScheme {
    model.appearance.colorScheme ?? systemScheme
  }

  private var isClaudeDirect: Bool {
    item.chatId == nil && item.resumeSessionId != nil
  }

  private var prompts: [HudItemPrompt] {
    item.itemQuestion?.prompts ?? []
  }

  private var contextText: String? {
    let candidate = item.itemQuestion?.context ?? item.detail
    guard let trimmed = candidate?.trimmingCharacters(in: .whitespacesAndNewlines), !trimmed.isEmpty else {
      return nil
    }
    return trimmed
  }

  var body: some View {
    let palette = HudPalette(scheme: resolvedScheme)

    VStack(spacing: 0) {
      // 1. Header
      VStack(alignment: .leading, spacing: 9) {
        HStack(spacing: 7) {
          VorssaintStatusBadge(label: item.statusLabel, color: palette.warning)
          Text(item.bot)
            .font(.system(size: 11.5, weight: .medium))
            .foregroundStyle(palette.secondaryText)
          if let updated = item.updatedAt {
            Text("· \(popupRelativeFormatter.localizedString(for: updated, relativeTo: Date()))")
              .font(.system(size: 11))
              .foregroundStyle(palette.tertiaryText)
          }
          Spacer(minLength: 8)
          if let issueUrl = item.issueUrl {
            PopupLinkPill(title: item.issueKey ?? "Ticket", symbolName: "link") {
              model.openExternalURL(issueUrl)
            }
          }
          if let prUrl = item.prUrls.first {
            PopupLinkPill(title: "PR", symbolName: "arrow.up.right.square") {
              model.openExternalURL(prUrl)
            }
          }
        }

        Text(item.title)
          .font(.system(size: 17, weight: .semibold))
          .tracking(-0.25)
          .foregroundStyle(palette.primaryText)
          .fixedSize(horizontal: false, vertical: true)
      }
      .padding(.horizontal, 22)
      .padding(.top, showTrafficLightInset ? 34 : 20)
      .padding(.bottom, 14)

      Divider().overlay(palette.divider)

      // 2. Scrollable Body
      Group {
        if useScrollView {
          ScrollView(.vertical, showsIndicators: true) {
            bodyContent(palette: palette)
          }
        } else {
          bodyContent(palette: palette)
        }
      }

      Divider().overlay(palette.divider)

      // 3. Footer Actions
      HStack(spacing: 8) {
        Button("Cancel", action: onClose)
          .keyboardShortcut(.cancelAction)
          .buttonStyle(PopupSecondaryButtonStyle(palette: palette))

        if let chatId = item.chatId {
          Button {
            model.openChat(bot: item.bot, chatId: chatId)
            onClose()
          } label: {
            Label("Open in Orca", systemImage: "arrow.up.forward.app")
          }
          .buttonStyle(PopupSecondaryButtonStyle(palette: palette))
        } else if let sid = item.resumeSessionId {
          Button {
            model.copyResumeCommand(sessionId: sid)
          } label: {
            Label("Copy Resume", systemImage: "terminal")
          }
          .buttonStyle(PopupSecondaryButtonStyle(palette: palette))
          if let cwd = item.workingDirectory {
            Button {
              model.openFolder(cwd)
            } label: {
              Label("Folder", systemImage: "folder")
            }
            .buttonStyle(PopupSecondaryButtonStyle(palette: palette))
          }
        }

        Spacer(minLength: 8)

        Button {
          submit()
        } label: {
          HStack(spacing: 6) {
            if draft.isSubmitting {
              ProgressView()
                .controlSize(.small)
                .scaleEffect(0.75)
            } else {
              Image(systemName: isClaudeDirect ? "doc.on.doc" : "paperplane.fill")
                .font(.system(size: 11, weight: .semibold))
            }
            Text(isClaudeDirect ? "Copy Answer" : "Send Answer")
              .font(.system(size: 12.5, weight: .semibold))
          }
          .foregroundStyle(.white)
          .padding(.horizontal, 14)
          .frame(height: 30)
          .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
              .fill(draft.canSubmit(for: item) ? palette.accentBlue : palette.accentBlue.opacity(0.4))
          )
        }
        .buttonStyle(PressScaleButtonStyle())
        .disabled(!draft.canSubmit(for: item))
        .keyboardShortcut(.return, modifiers: .command)
      }
      .padding(.horizontal, 22)
      .padding(.vertical, 13)
    }
    .frame(width: 560)
    .background {
      if reduceTransparency || !useVibrancy {
        palette.canvas
      } else {
        ZStack {
          MacVibrancyBackground(isDark: palette.isDark)
          palette.canvas.opacity(palette.isDark ? 0.72 : 0.80)
        }
      }
    }
    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    .overlay(
      RoundedRectangle(cornerRadius: 14, style: .continuous)
        .strokeBorder(palette.cardBorder, lineWidth: 1)
    )
    .preferredColorScheme(model.appearance.colorScheme)
  }

  @ViewBuilder
  private func bodyContent(palette: HudPalette) -> some View {
    VStack(alignment: .leading, spacing: 16) {
      if let contextText {
        MarkdownContextCard(blocks: parseMarkdownBlocks(contextText), palette: palette)
      }

      if !prompts.isEmpty {
        VStack(alignment: .leading, spacing: 14) {
          ForEach(Array(prompts.enumerated()), id: \.offset) { promptIndex, prompt in
            VStack(alignment: .leading, spacing: 8) {
              Text(prompts.count > 1 ? "\(promptIndex + 1). \(prompt.prompt)" : prompt.prompt)
                .font(.system(size: 13.5, weight: .semibold))
                .foregroundStyle(palette.primaryText)
                .fixedSize(horizontal: false, vertical: true)

              VStack(spacing: 7) {
                ForEach(Array(prompt.options.enumerated()), id: \.offset) { _, choice in
                  DecisionOptionRow(
                    choice: choice,
                    isSelected: draft.selectedChoices[promptIndex] == choice.label,
                    palette: palette
                  ) {
                    draft.toggleChoice(promptIndex: promptIndex, label: choice.label)
                  }
                }
              }
            }
          }
        }
      }

      VStack(alignment: .leading, spacing: 7) {
        Text(prompts.isEmpty ? "Your answer" : "Additional note or custom reply (optional)")
          .font(.system(size: 12, weight: .semibold))
          .foregroundStyle(palette.primaryText)

        ZStack(alignment: .topLeading) {
          TextEditor(text: $draft.freeformText)
            .font(.system(size: 12.5))
            .foregroundColor(palette.primaryText)
            .scrollContentBackground(.hidden)
            .padding(.horizontal, 8)
            .padding(.vertical, 8)
            .frame(minHeight: 78, maxHeight: 140)
            .background(palette.inputBackground, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            .overlay(
              RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(palette.cardBorder, lineWidth: 1)
            )
            .disabled(draft.isSubmitting)

          if draft.freeformText.isEmpty {
            Text(prompts.isEmpty ? "Type your answer or instructions…" : "Add context or reply in your own words…")
              .font(.system(size: 12.5))
              .foregroundStyle(palette.tertiaryText)
              .padding(.horizontal, 13)
              .padding(.vertical, 10)
              .allowsHitTesting(false)
          }
        }
      }

      if let error = draft.submitError {
        VStack(alignment: .leading, spacing: 8) {
          HStack(spacing: 6) {
            Image(systemName: "exclamationmark.triangle.fill")
              .font(.system(size: 12))
              .foregroundStyle(palette.danger)
            Text(error)
              .font(.system(size: 11.5))
              .foregroundStyle(palette.primaryText)
              .fixedSize(horizontal: false, vertical: true)
          }
          if item.chatId != nil {
            Button {
              model.copyTextAndOpenChat(draft.composedReply(for: item), item: item)
              onClose()
            } label: {
              Label("Copy & Open in Orca", systemImage: "doc.on.doc")
                .font(.system(size: 11.5, weight: .semibold))
            }
            .buttonStyle(PopupSecondaryButtonStyle(palette: palette))
          }
        }
        .padding(11)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(palette.danger.opacity(0.12), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(
          RoundedRectangle(cornerRadius: 10, style: .continuous)
            .strokeBorder(palette.danger.opacity(0.35), lineWidth: 1)
        )
      }
    }
    .padding(.horizontal, 22)
    .padding(.vertical, 16)
  }

  private func submit() {
    let reply = draft.composedReply(for: item)
    guard !reply.isEmpty, !draft.isSubmitting else { return }
    draft.isSubmitting = true
    draft.submitError = nil
    Task {
      defer { draft.isSubmitting = false }
      do {
        try await model.submitDecision(for: item, body: reply)
        onClose()
      } catch {
        draft.submitError = error.localizedDescription
      }
    }
  }
}

struct MarkdownContextCard: View {
  let blocks: [MarkdownBlock]
  let palette: HudPalette

  var body: some View {
    VStack(alignment: .leading, spacing: 9) {
      ForEach(Array(blocks.enumerated()), id: \.offset) { index, block in
        switch block {
        case .recommendation(let body):
          HStack(alignment: .top, spacing: 8) {
            Image(systemName: "sparkles")
              .font(.system(size: 12, weight: .semibold))
              .foregroundStyle(palette.accentBlue)
              .padding(.top, 1)
            VStack(alignment: .leading, spacing: 2) {
              Text("Recommendation")
                .font(.system(size: 10.5, weight: .bold))
                .tracking(0.3)
                .foregroundStyle(palette.accentBlue)
              Text(inlineMarkdown(body))
                .font(.system(size: 12.5))
                .foregroundStyle(palette.primaryText)
                .lineSpacing(2)
                .fixedSize(horizontal: false, vertical: true)
            }
          }
          .padding(10)
          .frame(maxWidth: .infinity, alignment: .leading)
          .background(palette.accentBlue.opacity(palette.isDark ? 0.14 : 0.09), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
          .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
              .strokeBorder(palette.accentBlue.opacity(0.32), lineWidth: 1)
          )

        case .heading(let title):
          Text(inlineMarkdown(title))
            .font(.system(size: 12, weight: .semibold))
            .foregroundStyle(palette.primaryText)
            .padding(.top, index == 0 ? 0 : 4)
            .fixedSize(horizontal: false, vertical: true)

        case .bullet(let text):
          HStack(alignment: .top, spacing: 7) {
            Text("•")
              .font(.system(size: 12.5, weight: .bold))
              .foregroundStyle(palette.accentBlue)
            Text(inlineMarkdown(text))
              .font(.system(size: 12.5))
              .foregroundStyle(palette.secondaryText)
              .lineSpacing(2)
              .fixedSize(horizontal: false, vertical: true)
          }

        case .paragraph(let text):
          Text(inlineMarkdown(text))
            .font(.system(size: 12.5))
            .foregroundStyle(palette.secondaryText)
            .lineSpacing(2.5)
            .fixedSize(horizontal: false, vertical: true)
        }
      }
    }
    .padding(13)
    .frame(maxWidth: .infinity, alignment: .leading)
    .background(palette.card, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    .overlay(
      RoundedRectangle(cornerRadius: 12, style: .continuous)
        .strokeBorder(palette.cardBorder, lineWidth: 1)
    )
  }

  private func inlineMarkdown(_ text: String) -> AttributedString {
    if let parsed = try? AttributedString(
      markdown: text,
      options: AttributedString.MarkdownParsingOptions(interpretedSyntax: .inlineOnlyPreservingWhitespace)
    ) {
      return parsed
    }
    return AttributedString(text)
  }
}

private struct DecisionOptionRow: View {
  @StateObject private var hoverState = LocalBoolState()

  let choice: HudItemQuestionChoice
  let isSelected: Bool
  let palette: HudPalette
  let action: () -> Void

  var body: some View {
    let background = isSelected
      ? palette.accentBlue.opacity(palette.isDark ? 0.18 : 0.10)
      : (hoverState.value ? palette.chipHover.opacity(0.6) : palette.card)
    let border = isSelected ? palette.accentBlue : palette.cardBorder

    Button(action: action) {
      HStack(alignment: .top, spacing: 10) {
        Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
          .font(.system(size: 15, weight: .semibold))
          .foregroundStyle(isSelected ? palette.accentBlue : palette.tertiaryText)
          .padding(.top, 1)

        VStack(alignment: .leading, spacing: 3) {
          HStack(spacing: 6) {
            Text(choice.label)
              .font(.system(size: 13, weight: .semibold))
              .foregroundStyle(palette.primaryText)
            if choice.recommended {
              HStack(spacing: 3) {
                Image(systemName: "star.fill")
                  .font(.system(size: 8.5, weight: .bold))
                Text("Recommended")
                  .font(.system(size: 10, weight: .semibold))
              }
              .foregroundStyle(palette.accentBlue)
              .padding(.horizontal, 6)
              .padding(.vertical, 2)
              .background(palette.accentBlue.opacity(0.14), in: Capsule())
            }
            Spacer(minLength: 0)
          }

          if let detail = choice.detail, !detail.isEmpty {
            Text(detail)
              .font(.system(size: 11.5))
              .foregroundStyle(palette.secondaryText)
              .fixedSize(horizontal: false, vertical: true)
          }
        }
      }
      .padding(.horizontal, 12)
      .padding(.vertical, 10)
      .frame(maxWidth: .infinity, alignment: .leading)
      .background(background, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
      .overlay(
        RoundedRectangle(cornerRadius: 10, style: .continuous)
          .strokeBorder(border, lineWidth: isSelected ? 1.5 : 1)
      )
    }
    .buttonStyle(PressScaleButtonStyle())
    .onHover { hoverState.value = $0 }
  }
}

private struct PopupLinkPill: View {
  @StateObject private var hoverState = LocalBoolState()
  @Environment(\.colorScheme) private var colorScheme

  let title: String
  let symbolName: String
  let action: () -> Void

  var body: some View {
    let palette = HudPalette(scheme: colorScheme)
    Button(action: action) {
      HStack(spacing: 4) {
        Image(systemName: symbolName)
          .font(.system(size: 9.5, weight: .semibold))
        Text(title)
          .font(.system(size: 10.5, weight: .medium))
      }
      .foregroundStyle(hoverState.value ? palette.primaryText : palette.secondaryText)
      .padding(.horizontal, 8)
      .padding(.vertical, 4)
      .background(hoverState.value ? palette.chipHover : palette.chip, in: Capsule())
    }
    .buttonStyle(PressScaleButtonStyle())
    .onHover { hoverState.value = $0 }
  }
}

private struct PopupSecondaryButtonStyle: ButtonStyle {
  let palette: HudPalette

  func makeBody(configuration: Configuration) -> some View {
    configuration.label
      .font(.system(size: 12, weight: .medium))
      .foregroundStyle(palette.primaryText)
      .padding(.horizontal, 12)
      .frame(height: 30)
      .background(
        RoundedRectangle(cornerRadius: 8, style: .continuous)
          .fill(configuration.isPressed ? palette.chipHover : palette.chip)
      )
      .overlay(
        RoundedRectangle(cornerRadius: 8, style: .continuous)
          .strokeBorder(palette.cardBorder, lineWidth: 1)
      )
      .scaleEffect(configuration.isPressed ? 0.97 : 1.0)
      .animation(.easeOut(duration: 0.1), value: configuration.isPressed)
  }
}
