import AppKit
import Combine
import SwiftUI

private let popupRelativeFormatter: RelativeDateTimeFormatter = {
  let formatter = RelativeDateTimeFormatter()
  formatter.unitsStyle = .short
  return formatter
}()

final class DecisionDraftState: ObservableObject {
  @Published var item: HudItem
  @Published var isLoadingDetails: Bool = false
  @Published var selectedChoices: [Int: String]
  @Published var freeformText: String = ""
  @Published var isSubmitting: Bool = false
  @Published var didSubmit: Bool = false
  @Published var submitError: String?
  @Published var appeared: Bool = false

  init(item: HudItem, initialSelections: [Int: String] = [:]) {
    self.item = item
    self.selectedChoices = initialSelections
  }

  func effectivePrompts(linkedQuestions: [HudQuestion]) -> [HudItemPrompt] {
    if let structured = item.itemQuestion?.prompts, !structured.isEmpty {
      return structured
    }
    let linkedWithOptions = linkedQuestions.filter { $0.itemId == item.linkKey && !$0.options.isEmpty }
    if !linkedWithOptions.isEmpty {
      return linkedWithOptions.map { q in
        HudItemPrompt(
          prompt: q.displaySubject,
          options: q.options.map { option in
            let parts = option.components(separatedBy: " | ")
            if parts.count >= 2 {
              let label = parts[0].trimmingCharacters(in: .whitespacesAndNewlines)
              let detail = parts.dropFirst().joined(separator: " | ").trimmingCharacters(in: .whitespacesAndNewlines)
              return HudItemQuestionChoice(label: label, detail: detail.isEmpty ? nil : detail, recommended: false)
            }
            return HudItemQuestionChoice(label: option, recommended: false)
          }
        )
      }
    }
    return []
  }

  func toggleChoice(promptIndex: Int, label: String) {
    if selectedChoices[promptIndex] == label {
      selectedChoices.removeValue(forKey: promptIndex)
    } else {
      selectedChoices[promptIndex] = label
    }
  }

  func selectRecommended(prompts: [HudItemPrompt]) {
    for (index, prompt) in prompts.enumerated() {
      if let rec = prompt.options.first(where: \.recommended) {
        selectedChoices[index] = rec.label
      }
    }
  }

  func hasUnselectedRecommended(prompts: [HudItemPrompt]) -> Bool {
    for (index, prompt) in prompts.enumerated() {
      if let rec = prompt.options.first(where: \.recommended), selectedChoices[index] != rec.label {
        return true
      }
    }
    return false
  }

  func composedReply(prompts: [HudItemPrompt]) -> String {
    composeDecisionReply(
      prompts: prompts,
      selections: selectedChoices,
      freeform: freeformText
    )
  }

  func canSubmit(prompts: [HudItemPrompt]) -> Bool {
    !isSubmitting && !didSubmit && !composedReply(prompts: prompts).isEmpty
  }
}

private final class DecisionWindow: NSWindow {
  override var canBecomeKey: Bool { true }
  override var canBecomeMain: Bool { true }
}

final class DecisionWindowController {
  private var window: DecisionWindow?

  func show(item: HudItem, model: MenuBarModel, initialSelections: [Int: String] = [:]) {
    close()

    let draft = DecisionDraftState(item: item, initialSelections: initialSelections)
    let promptCount = item.itemQuestion?.prompts.count ?? 0
    let desiredHeight: CGFloat = promptCount >= 2 ? 660 : 560
    let screenHeight = (NSScreen.main ?? NSScreen.screens.first)?.visibleFrame.height ?? 900
    let clampedHeight = min(desiredHeight, max(460, screenHeight - 96))

    let window = DecisionWindow(
      contentRect: NSRect(x: 0, y: 0, width: 580, height: clampedHeight),
      styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
      backing: .buffered,
      defer: false
    )
    window.title = item.title
    window.titleVisibility = .hidden
    window.titlebarAppearsTransparent = true
    window.isMovableByWindowBackground = true
    window.level = .floating
    window.collectionBehavior = [.moveToActiveSpace, .fullScreenAuxiliary]
    window.hasShadow = true
    window.isOpaque = false
    window.backgroundColor = .clear
    window.minSize = NSSize(width: 500, height: 440)
    window.isReleasedWhenClosed = false

    let rootView = DecisionPopupView(
      model: model,
      draft: draft,
      useScrollView: true,
      useVibrancy: true,
      showTrafficLightStrip: true,
      showSimulatedTrafficLights: false,
      animateOnAppear: true,
      onClose: { [weak self] in
        self?.close()
      }
    )
    window.contentView = NSHostingView(rootView: rootView)

    if let screen = NSScreen.main ?? NSScreen.screens.first {
      let frame = screen.visibleFrame
      let x = frame.midX - window.frame.width * 0.5
      let y = frame.midY - window.frame.height * 0.5 + 24
      window.setFrameOrigin(NSPoint(x: x, y: max(frame.minY + 24, y)))
    } else {
      window.center()
    }

    self.window = window
    NSApp.activate(ignoringOtherApps: true)
    window.makeKeyAndOrderFront(nil)
  }

  func close() {
    window?.close()
    window = nil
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
  @ObservedObject var model: MenuBarModel
  @ObservedObject var draft: DecisionDraftState
  var useScrollView: Bool = true
  var useVibrancy: Bool = true
  var showTrafficLightStrip: Bool = true
  var showSimulatedTrafficLights: Bool = false
  var animateOnAppear: Bool = true
  var fixedWidth: CGFloat = 580
  var bodyMaxHeight: CGFloat? = nil
  let onClose: () -> Void

  @Environment(\.colorScheme) private var systemScheme
  @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  private var item: HudItem { draft.item }

  private var resolvedScheme: ColorScheme {
    model.appearance.colorScheme ?? systemScheme
  }

  private var isClaudeDirect: Bool {
    item.chatId == nil && item.resumeSessionId != nil
  }

  private var prompts: [HudItemPrompt] {
    draft.effectivePrompts(linkedQuestions: model.snapshot.questions)
  }

  private var contextText: String? {
    let candidate = item.itemQuestion?.context ?? item.detail
    guard let trimmed = candidate?.trimmingCharacters(in: .whitespacesAndNewlines), !trimmed.isEmpty else {
      return nil
    }
    return trimmed
  }

  private var isVisible: Bool {
    !animateOnAppear || draft.appeared
  }

  var body: some View {
    let palette = HudPalette(scheme: resolvedScheme)
    let activePrompts = prompts
    let isUrgentProblem = item.stalled
    let accentGlow = isUrgentProblem ? palette.danger : palette.warning

    VStack(spacing: 0) {
      // 1. Dedicated 38pt Titlebar Strip surrounding native macOS traffic lights
      if showTrafficLightStrip {
        HStack(spacing: 8) {
          // Reserve exact 76pt pocket for native close / minimize / maximize buttons
          HStack(spacing: 8) {
            if showSimulatedTrafficLights {
              Circle().fill(Color(red: 1.0, green: 0.373, blue: 0.341)).frame(width: 12, height: 12)
              Circle().fill(Color(red: 0.996, green: 0.737, blue: 0.180)).frame(width: 12, height: 12)
              Circle().fill(Color(red: 0.157, green: 0.784, blue: 0.251)).frame(width: 12, height: 12)
            }
          }
          .frame(width: 76, alignment: .leading)
          .padding(.leading, 14)

          Spacer(minLength: 4)

          HStack(spacing: 6) {
            Image(nsImage: HudBranding.menuBarIcon)
              .resizable()
              .scaledToFit()
              .frame(width: 13, height: 13)
              .foregroundStyle(palette.secondaryText)
            Text("Decision · \(item.bot)")
              .font(.system(size: 11.5, weight: .medium))
              .foregroundStyle(palette.secondaryText)
              .lineLimit(1)
          }

          Spacer(minLength: 4)

          HStack(spacing: 5) {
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
          .frame(minWidth: 76, alignment: .trailing)
          .padding(.trailing, 14)
        }
        .frame(height: 38)
        .background(palette.isDark ? Color.white.opacity(0.025) : Color.black.opacity(0.02))
        .overlay(alignment: .bottom) {
          Rectangle()
            .fill(palette.divider)
            .frame(height: 1)
        }
      }

      // 2. Header
      VStack(alignment: .leading, spacing: 8) {
        HStack(spacing: 8) {
          VorssaintStatusBadge(
            label: item.statusLabel,
            color: isUrgentProblem ? palette.danger : palette.warning
          )
          if let updated = item.updatedAt {
            Text(popupRelativeFormatter.localizedString(for: updated, relativeTo: Date()))
              .font(.system(size: 11))
              .foregroundStyle(palette.tertiaryText)
          }
          Spacer()
          if !showTrafficLightStrip {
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
        }

        Text(item.title)
          .font(.system(size: 18, weight: .bold))
          .tracking(-0.3)
          .foregroundStyle(palette.primaryText)
          .fixedSize(horizontal: false, vertical: true)
      }
      .padding(.horizontal, 22)
      .padding(.top, 16)
      .padding(.bottom, 14)
      .opacity(isVisible ? 1 : 0)
      .offset(y: reduceMotion || isVisible ? 0 : 4)
      .animation(entranceAnimation(delay: 0.0), value: isVisible)

      Divider().overlay(palette.divider)

      // 3. Body
      Group {
        if useScrollView {
          ScrollView(.vertical, showsIndicators: true) {
            bodyContent(palette: palette, activePrompts: activePrompts)
          }
        } else if let bodyMaxHeight {
          bodyContent(palette: palette, activePrompts: activePrompts)
            .frame(maxHeight: bodyMaxHeight, alignment: .top)
            .clipped()
            .overlay(alignment: .bottom) {
              LinearGradient(
                colors: [Color.clear, palette.canvas.opacity(0.92)],
                startPoint: .top,
                endPoint: .bottom
              )
              .frame(height: 26)
              .allowsHitTesting(false)
            }
            .overlay(alignment: .topTrailing) {
              Capsule()
                .fill(Color.white.opacity(palette.isDark ? 0.22 : 0.24))
                .frame(width: 5, height: 115)
                .padding(.top, 12)
                .padding(.trailing, 4)
                .allowsHitTesting(false)
            }
        } else {
          bodyContent(palette: palette, activePrompts: activePrompts)
        }
      }

      Divider().overlay(palette.divider)

      // 4. Sticky Footer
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

        if let readiness = readinessLabel(prompts: activePrompts) {
          Text(readiness)
            .font(.system(size: 11, weight: .medium))
            .foregroundStyle(palette.tertiaryText)
        }

        Button {
          submit(prompts: activePrompts)
        } label: {
          HStack(spacing: 6) {
            if draft.didSubmit {
              Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 12, weight: .semibold))
            } else if draft.isSubmitting {
              ProgressView()
                .controlSize(.small)
                .scaleEffect(0.75)
            } else {
              Image(systemName: isClaudeDirect ? "doc.on.doc" : "paperplane.fill")
                .font(.system(size: 11, weight: .semibold))
            }
            Text(submitButtonTitle)
              .font(.system(size: 12.5, weight: .semibold))
          }
          .foregroundStyle(.white)
          .padding(.horizontal, 15)
          .frame(height: 31)
          .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
              .fill(submitButtonFill(palette: palette, prompts: activePrompts))
          )
        }
        .buttonStyle(PressScaleButtonStyle())
        .disabled(!draft.canSubmit(prompts: activePrompts))
        .keyboardShortcut(.return, modifiers: .command)
        .animation(.spring(response: 0.22, dampingFraction: 0.9), value: draft.didSubmit)
        .animation(.easeOut(duration: 0.15), value: draft.isSubmitting)
      }
      .padding(.horizontal, 22)
      .padding(.vertical, 13)
      .background(palette.isDark ? Color.black.opacity(0.18) : Color.white.opacity(0.35))
    }
    .frame(
      minWidth: useScrollView ? 500 : fixedWidth,
      maxWidth: useScrollView ? .infinity : fixedWidth,
      minHeight: useScrollView ? 440 : nil,
      maxHeight: useScrollView ? .infinity : nil
    )
    .background {
      ZStack(alignment: .top) {
        if reduceTransparency || !useVibrancy {
          palette.canvas
        } else {
          ZStack {
            MacVibrancyBackground(isDark: palette.isDark)
            palette.canvas.opacity(palette.isDark ? 0.72 : 0.82)
          }
        }
        RadialGradient(
          colors: [accentGlow.opacity(palette.isDark ? 0.18 : 0.11), Color.clear],
          center: .top,
          startRadius: 10,
          endRadius: 290
        )
        .frame(height: 220)
        .allowsHitTesting(false)
      }
    }
    .ignoresSafeArea(.all, edges: useScrollView ? .top : [])
    .overlay(
      RoundedRectangle(cornerRadius: 12, style: .continuous)
        .strokeBorder(
          LinearGradient(
            colors: [
              Color.white.opacity(palette.isDark ? 0.15 : 0.72),
              palette.cardBorder
            ],
            startPoint: .top,
            endPoint: .bottom
          ),
          lineWidth: 1
        )
    )
    .clipShape(RoundedRectangle(cornerRadius: showSimulatedTrafficLights ? 12 : 0, style: .continuous))
    .scaleEffect(reduceMotion || isVisible ? 1.0 : 0.96)
    .opacity(isVisible ? 1.0 : 0.0)
    .animation(entranceAnimation(delay: 0.0), value: isVisible)
    .preferredColorScheme(model.appearance.colorScheme)
    .onAppear {
      if animateOnAppear {
        draft.appeared = true
      } else {
        draft.appeared = true
      }
      if !model.isDemoMode && draft.item.itemQuestion?.prompts.isEmpty != false {
        draft.isLoadingDetails = true
        Task {
          defer { draft.isLoadingDetails = false }
          if let fetched = await model.fetchItemQuestion(for: draft.item) {
            draft.item.itemQuestion = fetched
          }
        }
      }
    }
  }

  private var submitButtonTitle: String {
    if draft.didSubmit { return "Sent" }
    if draft.isSubmitting { return "Sending…" }
    return isClaudeDirect ? "Copy Answer" : "Send Answer"
  }

  private func submitButtonFill(palette: HudPalette, prompts: [HudItemPrompt]) -> Color {
    if draft.didSubmit { return palette.success }
    return draft.canSubmit(prompts: prompts) ? palette.accentBlue : palette.accentBlue.opacity(0.42)
  }

  private func readinessLabel(prompts: [HudItemPrompt]) -> String? {
    if draft.didSubmit { return nil }
    let selectedCount = prompts.indices.filter { !(draft.selectedChoices[$0] ?? "").isEmpty }.count
    if prompts.count > 1 && selectedCount > 0 {
      return "\(selectedCount) of \(prompts.count) selected"
    }
    if draft.canSubmit(prompts: prompts) {
      return "⌘↩"
    }
    return nil
  }

  private func entranceAnimation(delay: Double) -> Animation? {
    guard animateOnAppear else { return nil }
    if reduceMotion {
      return .easeOut(duration: 0.16).delay(delay)
    }
    return .spring(response: 0.28, dampingFraction: 1.0).delay(delay)
  }

  @ViewBuilder
  private func bodyContent(palette: HudPalette, activePrompts: [HudItemPrompt]) -> some View {
    VStack(alignment: .leading, spacing: 16) {
      if let contextText {
        MarkdownContextCard(blocks: parseMarkdownBlocks(contextText), palette: palette)
          .opacity(isVisible ? 1 : 0)
          .offset(y: reduceMotion || isVisible ? 0 : 6)
          .animation(entranceAnimation(delay: 0.035), value: isVisible)
      }

      if draft.isLoadingDetails && activePrompts.isEmpty {
        HStack(spacing: 8) {
          ProgressView().controlSize(.small)
          Text("Loading options from Orca…")
            .font(.system(size: 12))
            .foregroundStyle(palette.secondaryText)
        }
        .padding(.vertical, 6)
      } else if !activePrompts.isEmpty {
        VStack(alignment: .leading, spacing: 14) {
          ForEach(Array(activePrompts.enumerated()), id: \.offset) { promptIndex, prompt in
            VStack(alignment: .leading, spacing: 8) {
              HStack(alignment: .center, spacing: 8) {
                Text(activePrompts.count > 1 ? "\(promptIndex + 1). \(prompt.prompt)" : prompt.prompt)
                  .font(.system(size: 13.5, weight: .semibold))
                  .foregroundStyle(palette.primaryText)
                  .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 4)
                if promptIndex == 0 && draft.hasUnselectedRecommended(prompts: activePrompts) {
                  Button {
                    withAnimation(reduceMotion ? nil : .spring(response: 0.24, dampingFraction: 0.88)) {
                      draft.selectRecommended(prompts: activePrompts)
                    }
                  } label: {
                    HStack(spacing: 4) {
                      Image(systemName: "sparkles")
                        .font(.system(size: 9.5, weight: .bold))
                      Text("Pick recommended")
                        .font(.system(size: 10.5, weight: .semibold))
                    }
                    .foregroundStyle(palette.accentBlue)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 4)
                    .background(palette.accentBlue.opacity(0.14), in: Capsule())
                  }
                  .buttonStyle(PressScaleButtonStyle())
                }
              }

              VStack(spacing: 7) {
                ForEach(Array(prompt.options.enumerated()), id: \.offset) { _, choice in
                  DecisionOptionRow(
                    choice: choice,
                    isSelected: draft.selectedChoices[promptIndex] == choice.label,
                    palette: palette,
                    reduceMotion: reduceMotion
                  ) {
                    if reduceMotion {
                      draft.toggleChoice(promptIndex: promptIndex, label: choice.label)
                    } else {
                      withAnimation(.spring(response: 0.22, dampingFraction: 0.86)) {
                        draft.toggleChoice(promptIndex: promptIndex, label: choice.label)
                      }
                    }
                  }
                }
              }
            }
          }
        }
        .opacity(isVisible ? 1 : 0)
        .offset(y: reduceMotion || isVisible ? 0 : 8)
        .animation(entranceAnimation(delay: 0.07), value: isVisible)
      }

      VStack(alignment: .leading, spacing: 7) {
        Text(activePrompts.isEmpty ? "Your answer" : "Additional note or custom reply (optional)")
          .font(.system(size: 12, weight: .semibold))
          .foregroundStyle(palette.primaryText)

        ZStack(alignment: .topLeading) {
          TextEditor(text: $draft.freeformText)
            .font(.system(size: 12.5))
            .foregroundColor(palette.primaryText)
            .scrollContentBackground(.hidden)
            .padding(.horizontal, 9)
            .padding(.vertical, 8)
            .frame(minHeight: 80, maxHeight: 144)
            .background(palette.inputBackground, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            .overlay(
              RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(
                  draft.freeformText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                    ? palette.cardBorder
                    : palette.accentBlue.opacity(0.65),
                  lineWidth: 1
                )
            )
            .animation(.easeOut(duration: 0.16), value: draft.freeformText.isEmpty)
            .disabled(draft.isSubmitting || draft.didSubmit)

          if draft.freeformText.isEmpty {
            Text(activePrompts.isEmpty ? "Type your answer or instructions…" : "Add context or reply in your own words…")
              .font(.system(size: 12.5))
              .foregroundStyle(palette.tertiaryText)
              .padding(.horizontal, 14)
              .padding(.vertical, 10)
              .allowsHitTesting(false)
          }
        }
      }
      .opacity(isVisible ? 1 : 0)
      .offset(y: reduceMotion || isVisible ? 0 : 8)
      .animation(entranceAnimation(delay: 0.105), value: isVisible)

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
              model.copyTextAndOpenChat(draft.composedReply(prompts: activePrompts), item: item)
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

  private func submit(prompts: [HudItemPrompt]) {
    let reply = draft.composedReply(prompts: prompts)
    guard !reply.isEmpty, !draft.isSubmitting, !draft.didSubmit else { return }
    draft.isSubmitting = true
    draft.submitError = nil
    Task {
      do {
        try await model.submitDecision(for: item, body: reply)
        draft.isSubmitting = false
        draft.didSubmit = true
        try? await Task.sleep(for: .milliseconds(420))
        onClose()
      } catch {
        draft.isSubmitting = false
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
          HStack(spacing: 0) {
            Rectangle()
              .fill(palette.accentBlue)
              .frame(width: 3)
            HStack(alignment: .top, spacing: 8) {
              Image(systemName: "sparkles")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(palette.accentBlue)
                .padding(.top, 1)
              VStack(alignment: .leading, spacing: 2) {
                Text("Recommendation")
                  .font(.system(size: 10.5, weight: .bold))
                  .tracking(0.35)
                  .foregroundStyle(palette.accentBlue)
                Text(inlineMarkdown(body))
                  .font(.system(size: 12.5))
                  .foregroundStyle(palette.primaryText)
                  .lineSpacing(2)
                  .fixedSize(horizontal: false, vertical: true)
              }
            }
            .padding(.horizontal, 11)
            .padding(.vertical, 10)
            Spacer(minLength: 0)
          }
          .background(
            LinearGradient(
              colors: [
                palette.accentBlue.opacity(palette.isDark ? 0.18 : 0.11),
                Color(red: 0.34, green: 0.36, blue: 0.92).opacity(palette.isDark ? 0.10 : 0.06)
              ],
              startPoint: .leading,
              endPoint: .trailing
            )
          )
          .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
          .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
              .strokeBorder(palette.accentBlue.opacity(0.30), lineWidth: 1)
          )

        case .heading(let title):
          Text(inlineMarkdown(title))
            .font(.system(size: 12.5, weight: .semibold))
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
    .padding(14)
    .frame(maxWidth: .infinity, alignment: .leading)
    .background(palette.card, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    .overlay(
      RoundedRectangle(cornerRadius: 12, style: .continuous)
        .strokeBorder(
          LinearGradient(
            colors: [
              Color.white.opacity(palette.isDark ? 0.13 : 0.70),
              palette.cardBorder
            ],
            startPoint: .top,
            endPoint: .bottom
          ),
          lineWidth: 1
        )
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
  let reduceMotion: Bool
  let action: () -> Void

  var body: some View {
    let border = isSelected ? palette.accentBlue : (hoverState.value ? palette.cardBorder.opacity(1.6) : palette.cardBorder)

    Button(action: action) {
      HStack(alignment: .top, spacing: 11) {
        Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
          .font(.system(size: 16, weight: .semibold))
          .foregroundStyle(isSelected ? palette.accentBlue : (hoverState.value ? palette.secondaryText : palette.tertiaryText))
          .scaleEffect(isSelected ? 1.04 : 1.0)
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
              .padding(.horizontal, 6.5)
              .padding(.vertical, 2)
              .background(palette.accentBlue.opacity(0.16), in: Capsule())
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
      .padding(.horizontal, 13)
      .padding(.vertical, 10.5)
      .frame(maxWidth: .infinity, alignment: .leading)
      .background {
        if isSelected {
          LinearGradient(
            colors: [
              palette.accentBlue.opacity(palette.isDark ? 0.22 : 0.13),
              palette.accentBlue.opacity(palette.isDark ? 0.12 : 0.06)
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
          )
        } else {
          hoverState.value ? palette.chipHover.opacity(0.65) : palette.card
        }
      }
      .clipShape(RoundedRectangle(cornerRadius: 10.5, style: .continuous))
      .overlay(
        RoundedRectangle(cornerRadius: 10.5, style: .continuous)
          .strokeBorder(border, lineWidth: isSelected ? 1.5 : 1)
      )
      .shadow(color: isSelected ? palette.accentBlue.opacity(palette.isDark ? 0.22 : 0.14) : Color.clear, radius: 6, y: 2)
    }
    .buttonStyle(PressScaleButtonStyle())
    .onHover { hoverState.value = $0 }
    .animation(reduceMotion ? nil : .easeOut(duration: 0.14), value: hoverState.value)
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
      .background(hoverState.value ? palette.chipHover : palette.chip.opacity(0.9), in: Capsule())
      .overlay(Capsule().strokeBorder(palette.cardBorder, lineWidth: 1))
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
      .frame(height: 31)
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
