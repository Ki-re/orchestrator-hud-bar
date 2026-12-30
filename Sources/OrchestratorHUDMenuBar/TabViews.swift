import SwiftUI

private let hudRelativeFormatter: RelativeDateTimeFormatter = {
  let formatter = RelativeDateTimeFormatter()
  formatter.unitsStyle = .short
  return formatter
}()

private func relativeTimeString(for date: Date) -> String {
  hudRelativeFormatter.localizedString(for: date, relativeTo: Date())
}

// MARK: - Tasks

struct TasksCardView: View {
  @Environment(\.colorScheme) private var colorScheme
  @ObservedObject var model: MenuBarModel

  private let chipColumns = Array(repeating: GridItem(.flexible(), spacing: 5), count: 5)

  private var filteredItems: [HudItem] {
    model.snapshot.items.filter { item in
      switch model.taskFilter {
      case .all: !item.isClosed
      case .attention: item.stalled || item.needsInput
      case .active: item.isActive
      case .waiting: item.isWaiting || item.isScheduled
      case .queued: item.isQueued
      }
    }
  }

  private var visibleQuestions: [HudQuestion] {
    switch model.taskFilter {
    case .all, .attention: model.snapshot.unlinkedQuestions
    case .active, .waiting, .queued: []
    }
  }

  var body: some View {
    let palette = HudPalette(scheme: colorScheme)
    let items = filteredItems
    let questions = visibleQuestions

    VorssaintCard {
      VStack(alignment: .leading, spacing: 11) {
        HStack {
          Text(summaryLine)
            .font(.system(size: 12.5, weight: .medium))
            .foregroundStyle(palette.primaryText)
          Spacer()
          if model.snapshot.effectiveMaxSlots > 0 {
            Text("\(model.snapshot.slotsRunning)/\(model.snapshot.effectiveMaxSlots) slots")
              .font(.system(size: 11, weight: .medium).monospacedDigit())
              .foregroundStyle(palette.secondaryText)
          }
        }

        LazyVGrid(columns: chipColumns, spacing: 6) {
          ForEach(TaskFilterChip.allCases) { chip in
            VorssaintChip(
              title: chip.label,
              isSelected: model.taskFilter == chip,
              activeColor: chip == .attention && model.snapshot.attentionCount > 0 ? palette.warningBanner : palette.accentBlue
            ) {
              model.toggleTaskFilter(chip)
            }
          }
        }

        if model.taskFilter != .all {
          Text("Click a chip to filter. Click again to reset")
            .font(.system(size: 10.5))
            .foregroundStyle(palette.tertiaryText)
        }

        if questions.isEmpty && items.isEmpty {
          Divider().overlay(palette.divider)
          VStack(spacing: 6) {
            Image(systemName: "checkmark.circle")
              .font(.system(size: 20))
              .foregroundStyle(palette.secondaryText)
            Text(model.taskFilter == .all ? "No open tasks" : "No matching tasks")
              .font(.system(size: 12.5, weight: .semibold))
              .foregroundStyle(palette.primaryText)
            Text(
              model.taskFilter == .all
                ? (model.includeWorkerQuestions ? "Open bot items and worker questions appear here." : "Open bot items appear here.")
                : "Choose All to view every open task."
            )
              .font(.system(size: 11))
              .foregroundStyle(palette.secondaryText)
              .multilineTextAlignment(.center)
          }
          .frame(maxWidth: .infinity)
          .padding(.vertical, 14)
        } else {
          VStack(alignment: .leading, spacing: 10) {
            ForEach(questions) { question in
              Divider().overlay(palette.divider)
              QuestionEntryView(model: model, question: question)
            }
            ForEach(items) { item in
              Divider().overlay(palette.divider)
              TaskEntryView(model: model, item: item)
            }
          }
        }
      }
    }
  }

  private var summaryLine: String {
    let s = model.snapshot
    let waitingTotal = s.waiting + s.scheduled
    if s.stalled > 0 && s.needsYou > 0 {
      return "\(s.stalled) stalled · \(s.needsYou) waiting on you"
    }
    if s.stalled > 0 {
      let base = "\(s.stalled) \(s.stalled == 1 ? "task" : "tasks") stalled"
      return s.inProgress > 0 ? "\(base) · \(s.inProgress) active" : base
    }
    if s.needsYou > 0 {
      let base = "\(s.needsYou) \(s.needsYou == 1 ? "decision" : "decisions") waiting"
      return s.inProgress > 0 ? "\(base) · \(s.inProgress) active" : base
    }
    if s.inProgress > 0 && waitingTotal > 0 {
      return "\(s.inProgress) active · \(waitingTotal) waiting"
    }
    if s.inProgress > 0 {
      return "\(s.inProgress) \(s.inProgress == 1 ? "task" : "tasks") active"
    }
    if waitingTotal > 0 {
      return "\(waitingTotal) \(waitingTotal == 1 ? "task" : "tasks") waiting"
    }
    if s.queued > 0 {
      return "\(s.queued) queued to start"
    }
    return "All clear"
  }
}

private struct TaskEntryView: View {
  @Environment(\.colorScheme) private var colorScheme
  @ObservedObject var model: MenuBarModel
  let item: HudItem

  private var linkedQuestions: [HudQuestion] {
    model.snapshot.questions.filter { $0.itemId == item.linkKey }
  }

  var body: some View {
    let palette = HudPalette(scheme: colorScheme)
    VStack(alignment: .leading, spacing: 6) {
      HStack(spacing: 6) {
        VorssaintStatusBadge(label: item.statusLabel, color: statusColor(palette))
        Spacer()
        if let brand = AgentBrand.match(item.bot) {
          AgentBrandIcon(brand: brand, size: 13)
            .help(brand.displayName)
            .accessibilityLabel(brand.displayName)
        } else {
          Text(item.bot)
            .font(.system(size: 10.5))
            .foregroundStyle(palette.tertiaryText)
        }
        if let date = item.scheduledFor ?? item.updatedAt {
          Text(relativeTimeString(for: date))
            .font(.system(size: 10.5))
            .foregroundStyle(palette.tertiaryText)
        }
      }

      Text(item.title)
        .font(.system(size: 12.5, weight: .semibold))
        .foregroundStyle(palette.primaryText)
        .lineLimit(2)

      if let itemQuestion = item.itemQuestion {
        ItemQuestionView(model: model, item: item, question: itemQuestion)
      } else if let detail = item.detail {
        Text(detail)
          .font(.system(size: 11.5))
          .foregroundStyle(palette.secondaryText)
          .lineLimit(2)
      }

      if item.needsInput || item.issueUrl != nil || !item.prUrls.isEmpty || item.chatId != nil || item.resumeSessionId != nil || item.workingDirectory != nil {
        FlowRowLayout(spacing: 6) {
          if item.needsInput {
            ActionMiniPill(title: "Open", symbolName: "square.and.pencil") {
              model.openDecisionPopup(for: item)
            }
          }
          if let issueUrl = item.issueUrl {
            ActionMiniPill(title: item.issueKey ?? "Ticket", symbolName: "link") {
              model.openExternalURL(issueUrl)
            }
          }
          if let prUrl = item.prUrls.first {
            ActionMiniPill(title: "PR", symbolName: "arrow.up.right.square") {
              model.openExternalURL(prUrl)
            }
          }
          if let chatId = item.chatId {
            ActionMiniPill(title: "Open chat", symbolName: "bubble.left.and.bubble.right") {
              model.openChat(bot: item.bot, chatId: chatId)
            }
          }
          if let resumeId = item.resumeSessionId, item.chatId == nil {
            ActionMiniPill(title: "Copy resume", symbolName: "terminal") {
              model.copyResumeCommand(sessionId: resumeId)
            }
          }
          if let cwd = item.workingDirectory, item.chatId == nil {
            ActionMiniPill(title: "Folder", symbolName: "folder") {
              model.openFolder(cwd)
            }
          }
        }
      }

      ForEach(linkedQuestions) { question in
        Divider().overlay(palette.divider)
        QuestionEntryView(model: model, question: question)
      }
    }
  }

  private func statusColor(_ palette: HudPalette) -> Color {
    if item.stalled { return palette.danger }
    if item.needsInput { return palette.warning }
    if item.isScheduled { return palette.accentBlue }
    if item.normalizedStatus == "in-progress" { return palette.success }
    return palette.secondaryText
  }
}

private struct ItemQuestionView: View {
  @Environment(\.colorScheme) private var colorScheme
  @ObservedObject var model: MenuBarModel
  let item: HudItem
  let question: HudItemQuestion

  var body: some View {
    let palette = HudPalette(scheme: colorScheme)
    VStack(alignment: .leading, spacing: 7) {
      if let context = question.context {
        let short = summarizeContextPlain(context, limit: 140)
        Text(short)
          .font(.system(size: 11.5))
          .foregroundStyle(palette.secondaryText)
          .fixedSize(horizontal: false, vertical: true)
        if context.trimmingCharacters(in: .whitespacesAndNewlines) != short {
          VorssaintDisclosure("Full context") {
            MarkdownContextCard(blocks: parseMarkdownBlocks(context), palette: palette)
          }
        }
      }

      ForEach(Array(question.prompts.enumerated()), id: \.offset) { promptIndex, prompt in
        VStack(alignment: .leading, spacing: 5) {
          Text(prompt.prompt)
            .font(.system(size: 11.5, weight: .semibold))
            .foregroundStyle(palette.primaryText)
          FlowRowLayout(spacing: 6) {
            ForEach(Array(prompt.options.enumerated()), id: \.offset) { _, choice in
              VorssaintChip(
                title: choice.recommended ? "\(choice.label) ★" : choice.label,
                isSelected: choice.recommended,
                activeColor: palette.accentBlue,
                fullWidth: false
              ) {
                model.openDecisionPopup(for: item, initialSelections: [promptIndex: choice.label])
              }
            }
          }
          let detailedChoices = prompt.options.filter { !($0.detail ?? "").isEmpty }
          if !detailedChoices.isEmpty {
            VStack(alignment: .leading, spacing: 2) {
              ForEach(Array(detailedChoices.enumerated()), id: \.offset) { _, choice in
                if let detail = choice.detail {
                  Text("• \(choice.label)\(choice.recommended ? " ★" : "") — \(detail)")
                    .font(.system(size: 10.5))
                    .foregroundStyle(palette.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
                }
              }
            }
          }
        }
      }
    }
  }
}

private func summarizeContextPlain(_ text: String, limit: Int) -> String {
  let blocks = parseMarkdownBlocks(text)
  let preferred: String = {
    if let para = blocks.first(where: { if case .paragraph = $0 { true } else { false } }),
       case .paragraph(let body) = para {
      return body
    }
    if let rec = blocks.first(where: { if case .recommendation = $0 { true } else { false } }),
       case .recommendation(let body) = rec {
      return "Recommended: \(body)"
    }
    return text
  }()
  let plain = preferred
    .replacingOccurrences(of: "**", with: "")
    .replacingOccurrences(of: "__", with: "")
  return summarizeText(plain, limit: limit)
}

private struct QuestionEntryView: View {
  @Environment(\.colorScheme) private var colorScheme
  @ObservedObject var model: MenuBarModel
  let question: HudQuestion

  private var draftBinding: Binding<String> {
    Binding(
      get: { model.answerDrafts[question.id] ?? "" },
      set: { model.answerDrafts[question.id] = $0 }
    )
  }

  var body: some View {
    let palette = HudPalette(scheme: colorScheme)
    let isSending = model.answeringQuestionId == question.id
    let summary = summarizeText(question.body, limit: 150)

    VStack(alignment: .leading, spacing: 6) {
      HStack {
        VorssaintStatusBadge(label: "Question", color: palette.warning)
        Spacer()
        if let createdAt = question.createdAt {
          Text(relativeTimeString(for: createdAt))
            .font(.system(size: 10.5))
            .foregroundStyle(palette.tertiaryText)
        }
      }

      Text(question.displaySubject)
        .font(.system(size: 12, weight: .semibold))
        .foregroundStyle(palette.primaryText)

      Text(summary)
        .font(.system(size: 11.5))
        .foregroundStyle(palette.secondaryText)
        .fixedSize(horizontal: false, vertical: true)

      if summary != question.body.trimmingCharacters(in: .whitespacesAndNewlines) {
        VorssaintDisclosure("Read full question") {
          Text(question.body)
            .font(.system(size: 11))
            .foregroundStyle(palette.secondaryText)
            .fixedSize(horizontal: false, vertical: true)
        }
      }

      if !question.options.isEmpty {
        FlowRowLayout(spacing: 6) {
          ForEach(question.options, id: \.self) { option in
            VorssaintChip(title: option, isSelected: false, fullWidth: false) {
              model.answerQuestion(question, body: option)
            }
            .disabled(isSending)
          }
        }
      }

      HStack(spacing: 6) {
        TextField("Write an answer…", text: draftBinding)
          .textFieldStyle(.plain)
          .font(.system(size: 11.5))
          .padding(.horizontal, 9)
          .padding(.vertical, 6)
          .background(palette.inputBackground, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
          .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(palette.cardBorder, lineWidth: 1))
          .disabled(isSending)
          .onSubmit {
            model.answerQuestion(question, body: draftBinding.wrappedValue)
          }

        VorssaintChip(
          title: isSending ? "…" : "Send",
          isSelected: !draftBinding.wrappedValue.trimmingCharacters(in: .whitespaces).isEmpty,
          fullWidth: false
        ) {
          model.answerQuestion(question, body: draftBinding.wrappedValue)
        }
        .disabled(isSending || draftBinding.wrappedValue.trimmingCharacters(in: .whitespaces).isEmpty)
      }
    }
  }
}

private struct ActionMiniPill: View {
  @Environment(\.colorScheme) private var colorScheme
  @StateObject private var hoverState = LocalBoolState()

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

// MARK: - Agents

struct AgentsCardView: View {
  @Environment(\.colorScheme) private var colorScheme
  @ObservedObject var model: MenuBarModel

  private let chipColumns = Array(repeating: GridItem(.flexible(), spacing: 5), count: 5)

  private var filteredAgents: [HudAgent] {
    model.snapshot.agents.filter { agent in
      switch model.agentFilter {
      case .all: true
      case .working: agent.isWorking
      case .input: agent.needsInput
      case .waiting: agent.isWaiting
      case .scheduled: agent.isScheduled
      }
    }
  }

  var body: some View {
    let palette = HudPalette(scheme: colorScheme)
    let agents = filteredAgents

    VorssaintCard {
      VStack(alignment: .leading, spacing: 11) {
        Text(agentsSummaryLine)
          .font(.system(size: 12.5, weight: .medium))
          .foregroundStyle(palette.primaryText)

        LazyVGrid(columns: chipColumns, spacing: 7) {
          ForEach(AgentFilterChip.allCases) { chip in
            VorssaintChip(
              title: chip.label,
              isSelected: model.agentFilter == chip
            ) {
              model.toggleAgentFilter(chip)
            }
          }
        }

        if agents.isEmpty {
          Divider().overlay(palette.divider)
          Text("No agents in this state.")
            .font(.system(size: 11.5))
            .foregroundStyle(palette.secondaryText)
            .frame(maxWidth: .infinity, alignment: .center)
            .padding(.vertical, 14)
        } else {
          VStack(alignment: .leading, spacing: 9) {
            ForEach(agents) { agent in
              Divider().overlay(palette.divider)
              VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                  VorssaintStatusBadge(label: agent.stateLabel, color: agentColor(agent, palette: palette))
                  if let provider = agent.agent {
                    AgentLogoBadge(provider: provider, isEnabled: true, size: 13)
                  }
                  Spacer()
                  if let started = agent.stateStartedAt {
                    Text(relativeTimeString(for: started))
                      .font(.system(size: 10.5))
                      .foregroundStyle(palette.tertiaryText)
                  }
                }

                Text(agent.displayTitle)
                  .font(.system(size: 12.5, weight: .semibold))
                  .foregroundStyle(palette.primaryText)
                  .lineLimit(1)

                let meta = [agent.workspace, agent.branch].compactMap { $0 }.joined(separator: " · ")
                if !meta.isEmpty {
                  Text(meta)
                    .font(.system(size: 11))
                    .foregroundStyle(palette.tertiaryText)
                    .lineLimit(1)
                }
                if let comment = agent.stageComment ?? agent.lastMessage {
                  Text(comment)
                    .font(.system(size: 11))
                    .foregroundStyle(palette.secondaryText)
                    .lineLimit(2)
                }
                if agent.resumeSessionId != nil || agent.workingDirectory != nil {
                  HStack(spacing: 6) {
                    if let sid = agent.resumeSessionId {
                      ActionMiniPill(title: "Copy resume", symbolName: "terminal") {
                        model.copyResumeCommand(sessionId: sid)
                      }
                    }
                    if let cwd = agent.workingDirectory {
                      ActionMiniPill(title: "Folder", symbolName: "folder") {
                        model.openFolder(cwd)
                      }
                    }
                    Spacer()
                  }
                  .padding(.top, 2)
                }
              }
            }
          }
        }
      }
    }
  }

  private var agentsSummaryLine: String {
    let inputCount = model.snapshot.agents.filter(\.needsInput).count
    if inputCount > 0 {
      return "\(model.snapshot.working) working · \(inputCount) awaiting reply · \(model.snapshot.agents.count) total"
    }
    return "\(model.snapshot.working) working · \(model.snapshot.agents.count) total"
  }

  private func agentColor(_ agent: HudAgent, palette: HudPalette) -> Color {
    switch agent.normalizedState {
    case "needs-input": palette.warning
    case "working": palette.success
    case "scheduled": palette.accentBlue
    default: palette.secondaryText
    }
  }
}

// MARK: - Automations (Watchers & Schedules)

struct AutomationsCardView: View {
  @Environment(\.colorScheme) private var colorScheme
  let automations: [HudAutomation]
  let isWatcher: Bool
  var sourceMode: HudDataSourceMode = .orca

  var body: some View {
    let palette = HudPalette(scheme: colorScheme)
    VorssaintCard {
      if automations.isEmpty {
        VStack(spacing: 6) {
          Image(systemName: isWatcher ? "eye.slash" : "clock")
            .font(.system(size: 20))
            .foregroundStyle(palette.secondaryText)
          Text(isWatcher ? "No PR watchers" : "No schedules")
            .font(.system(size: 12.5, weight: .semibold))
            .foregroundStyle(palette.primaryText)
          Text(emptySubtitle)
            .font(.system(size: 11))
            .foregroundStyle(palette.secondaryText)
            .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 16)
      } else {
        VStack(alignment: .leading, spacing: 10) {
          ForEach(Array(automations.enumerated()), id: \.element.id) { index, automation in
            if index > 0 { Divider().overlay(palette.divider) }
            VStack(alignment: .leading, spacing: 5) {
              HStack(spacing: 6) {
                Circle()
                  .fill(automation.isEnabled ? palette.success : palette.tertiaryText)
                  .frame(width: 6, height: 6)
                Text(automation.name)
                  .font(.system(size: 12.5, weight: .semibold))
                  .foregroundStyle(palette.primaryText)
                  .lineLimit(1)
                Spacer()
                AgentLogoBadge(provider: automation.agent, isEnabled: automation.isEnabled, size: 13.5)
              }

              if isWatcher {
                HStack(spacing: 5) {
                  ForEach(automation.triggers.prefix(3), id: \.self) { trigger in
                    Text(trigger)
                      .font(.system(size: 10.5, weight: .medium))
                      .foregroundStyle(palette.secondaryText)
                      .padding(.horizontal, 7)
                      .padding(.vertical, 2)
                      .background(palette.chip, in: Capsule())
                  }
                }
              } else {
                Text(automation.schedule)
                  .font(.system(size: 11, design: .monospaced))
                  .foregroundStyle(palette.secondaryText)
              }

              HStack {
                Text(automation.isEnabled ? (isWatcher ? "Watching" : "Enabled") : "Paused")
                  .font(.system(size: 10.5))
                  .foregroundStyle(palette.tertiaryText)
                Spacer()
                if let deadline = automation.deadline {
                  Text("\(isWatcher ? "Deadline" : "Next") \(relativeTimeString(for: deadline))")
                    .font(.system(size: 10.5))
                    .foregroundStyle(palette.secondaryText)
                }
              }
            }
          }
        }
      }
    }
  }

  private var emptySubtitle: String {
    if sourceMode == .claude {
      return isWatcher
        ? "Claude Direct tracks local sessions and tasks. Switch to Orca or Both for PR watchers."
        : "No local Claude schedules found in ~/.claude/schedules. Switch to Orca or Both for Orca automations."
    }
    return isWatcher
      ? "Event-driven PR automations appear here."
      : "Recurring and one-time schedules appear here."
  }
}

// MARK: - Slots

struct SlotsCardView: View {
  @Environment(\.colorScheme) private var colorScheme
  @ObservedObject var model: MenuBarModel

  private var slotChipColumns: [GridItem] {
    let count = model.snapshot.slots.count >= 9 ? 5 : 4
    return Array(repeating: GridItem(.flexible(), spacing: 7), count: count)
  }

  private var selectedSlot: HudSlot? {
    model.snapshot.slots.first(where: { $0.id == model.selectedSlotId }) ?? model.snapshot.slots.first
  }

  var body: some View {
    let palette = HudPalette(scheme: colorScheme)
    let slots = model.snapshot.slots
    let running = model.snapshot.slotsRunning
    let maxSlots = model.snapshot.effectiveMaxSlots

    VorssaintCard {
      VStack(alignment: .leading, spacing: 11) {
        if !model.snapshot.slotsConfigured {
          VStack(spacing: 6) {
            Image(systemName: "square.grid.2x2")
              .font(.system(size: 20))
              .foregroundStyle(palette.secondaryText)
            Text("No slot pool configured")
              .font(.system(size: 12.5, weight: .semibold))
              .foregroundStyle(palette.primaryText)
            Text("Set slotCommand in Orchestrator HUD plugin settings to track local stack capacity.")
              .font(.system(size: 11))
              .foregroundStyle(palette.secondaryText)
              .multilineTextAlignment(.center)
          }
          .frame(maxWidth: .infinity)
          .padding(.vertical, 14)
        } else if let error = model.snapshot.slotsError, slots.isEmpty {
          VStack(alignment: .leading, spacing: 8) {
            Label("Could not load slots", systemImage: "exclamationmark.triangle.fill")
              .font(.system(size: 12.5, weight: .semibold))
              .foregroundStyle(palette.warning)
            Text(error)
              .font(.system(size: 11))
              .foregroundStyle(palette.secondaryText)
              .lineLimit(3)
            VorssaintChip(title: "Retry", symbolName: "arrow.clockwise", isSelected: true, fullWidth: false) {
              model.retrySlots()
            }
          }
        } else if slots.isEmpty {
          HStack(spacing: 8) {
            ProgressView().controlSize(.small)
            Text("Reading local stack slots…")
              .font(.system(size: 12))
              .foregroundStyle(palette.secondaryText)
          }
          .frame(maxWidth: .infinity, alignment: .center)
          .padding(.vertical, 16)
        } else {
          VStack(alignment: .leading, spacing: 6) {
            HStack {
              Text(maxSlots > 0 ? "\(running) of \(maxSlots) running" : "\(running) running")
                .font(.system(size: 12.5, weight: .medium))
                .foregroundStyle(palette.primaryText)
              Spacer()
              if model.isLoadingSlots {
                ProgressView().controlSize(.small).scaleEffect(0.68)
              }
            }
            if maxSlots > 0 {
              GeometryReader { geo in
                let fraction = min(1.0, max(0.0, CGFloat(running) / CGFloat(maxSlots)))
                ZStack(alignment: .leading) {
                  Capsule().fill(palette.chip)
                  Capsule().fill(running >= maxSlots ? palette.warning : palette.accentBlue)
                    .frame(width: max(fraction > 0 ? 6 : 0, geo.size.width * fraction))
                }
              }
              .frame(height: 5)
            }
          }

          LazyVGrid(columns: slotChipColumns, spacing: 7) {
            ForEach(slots) { slot in
              VorssaintSlotChip(
                label: slot.displayNumber,
                isRunning: slot.isRunning,
                isReserved: slot.isReserved,
                isSelected: selectedSlot?.id == slot.id
              ) {
                model.selectedSlotId = slot.id
              }
            }
          }

          Text("Click a slot chip to inspect its lease and task")
            .font(.system(size: 10.5))
            .foregroundStyle(palette.tertiaryText)

          if let slot = selectedSlot {
            Divider().overlay(palette.divider)
            HStack(alignment: .top, spacing: 8) {
              VStack(alignment: .leading, spacing: 2) {
                Text("Slot \(slot.displayNumber) · \(slot.stateSummary)")
                  .font(.system(size: 12, weight: .semibold))
                  .foregroundStyle(palette.primaryText)
                Text(slot.issue ?? slot.holder ?? (slot.isReserved ? "Reserved base slot" : "Free and ready"))
                  .font(.system(size: 11))
                  .foregroundStyle(palette.secondaryText)
              }
              Spacer()
              if let url = slot.issueUrl {
                ActionMiniPill(title: slot.issueKey ?? "Ticket", symbolName: "link") {
                  model.openExternalURL(url)
                }
              }
            }
          }

          VorssaintDisclosure("All slots") {
            VStack(alignment: .leading, spacing: 6) {
              ForEach(slots) { slot in
                HStack(spacing: 8) {
                  Text(slot.displayNumber)
                    .font(.system(size: 11.5, weight: .semibold).monospacedDigit())
                    .frame(width: 18, alignment: .leading)
                    .foregroundStyle(palette.primaryText)
                  Text(slot.stateSummary)
                    .font(.system(size: 11))
                    .foregroundStyle(slot.isRunning ? palette.success : (slot.isReserved ? palette.reserved : palette.secondaryText))
                  Spacer()
                  Text(slot.issueKey ?? slot.issue ?? slot.holder ?? "—")
                    .font(.system(size: 11))
                    .foregroundStyle(palette.tertiaryText)
                    .lineLimit(1)
                }
              }
            }
          }
        }
      }
    }
  }
}

// MARK: - Settings

struct SettingsCardView: View {
  @Environment(\.colorScheme) private var colorScheme
  @ObservedObject var model: MenuBarModel

  private let intervalOptions = [10, 20, 30, 60]
  private let chipColumns = Array(repeating: GridItem(.flexible(), spacing: 7), count: 4)

  var body: some View {
    let palette = HudPalette(scheme: colorScheme)

    VorssaintCard {
      VStack(alignment: .leading, spacing: 12) {
        HStack {
          VStack(alignment: .leading, spacing: 1) {
            Text("Claude Code integration")
              .font(.system(size: 12.5, weight: .medium))
              .foregroundStyle(palette.primaryText)
            Text("Show Orca / Claude switcher and read ~/.claude")
              .font(.system(size: 10.5))
              .foregroundStyle(palette.tertiaryText)
          }
          Spacer()
          Toggle("Claude Code integration", isOn: $model.claudeEnabled)
            .labelsHidden()
            .toggleStyle(.switch)
            .tint(palette.accentBlue)
        }

        if model.claudeEnabled {
          VStack(alignment: .leading, spacing: 6) {
            Text("Data source")
              .font(.system(size: 12.5, weight: .medium))
              .foregroundStyle(palette.primaryText)
            HStack(spacing: 7) {
              ForEach(HudDataSourceMode.allCases) { mode in
                VorssaintChip(
                  title: mode.label,
                  isSelected: model.sourceMode == mode
                ) {
                  model.setSourceMode(mode)
                }
              }
            }
            Text("Read from Orca, Claude Code directly, or both")
              .font(.system(size: 10.5))
              .foregroundStyle(palette.tertiaryText)
          }
        }

        if model.effectiveSourceMode != .claude {
          Divider().overlay(palette.divider)

          HStack {
            VStack(alignment: .leading, spacing: 1) {
              Text("Include worker questions")
                .font(.system(size: 12.5, weight: .medium))
                .foregroundStyle(palette.primaryText)
              Text("Flag lead-to-dispatcher asks as Needs input")
                .font(.system(size: 10.5))
                .foregroundStyle(palette.tertiaryText)
            }
            Spacer()
            Toggle("Include worker questions", isOn: $model.includeWorkerQuestions)
              .labelsHidden()
              .toggleStyle(.switch)
              .tint(palette.accentBlue)
          }
        }

        Divider().overlay(palette.divider)

        HStack {
          VStack(alignment: .leading, spacing: 1) {
            Text("Auto-refresh")
              .font(.system(size: 12.5, weight: .medium))
              .foregroundStyle(palette.primaryText)
            Text("Active until you turn it off")
              .font(.system(size: 10.5))
              .foregroundStyle(palette.tertiaryText)
          }
          Spacer()
          Toggle("Auto-refresh", isOn: $model.autoRefreshEnabled)
            .labelsHidden()
            .toggleStyle(.switch)
            .tint(palette.accentBlue)
        }

        LazyVGrid(columns: chipColumns, spacing: 7) {
          ForEach(intervalOptions, id: \.self) { seconds in
            VorssaintChip(
              title: "\(seconds)s",
              isSelected: model.refreshIntervalSeconds == seconds
            ) {
              model.refreshIntervalSeconds = seconds
            }
          }
        }

        Text("Click a chip to change refresh interval")
          .font(.system(size: 10.5))
          .foregroundStyle(palette.tertiaryText)

        HStack(spacing: 7) {
          ForEach(HudAppearance.allCases) { mode in
            VorssaintChip(
              title: mode.label,
              isSelected: model.appearance == mode
            ) {
              model.appearance = mode
            }
          }
        }

        if model.claudeEnabled {
          VorssaintDisclosure("Claude Code hooks (optional)") {
            VStack(alignment: .leading, spacing: 7) {
              Text("Add optional hooks to ~/.claude/settings.json for instant approval and turn updates without waiting on polling.")
                .font(.system(size: 11))
                .foregroundStyle(palette.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
              VorssaintChip(
                title: "Copy hook snippet",
                symbolName: "doc.on.doc",
                isSelected: true,
                fullWidth: false
              ) {
                model.copyClaudeHookSnippet()
              }
            }
          }
        }

        VorssaintDisclosure("Configuration") {
          VStack(alignment: .leading, spacing: 6) {
            ConfigLine(label: "Source mode", value: model.effectiveSourceMode.label)
            if model.effectiveSourceMode != .orca {
              ConfigLine(label: "Claude CLI", value: model.resolvedClaudePath)
              ConfigLine(label: "Claude dir", value: model.resolvedClaudeDir)
            }
            if model.effectiveSourceMode != .claude {
              ConfigLine(label: "Orca CLI", value: model.resolvedOrcaPath)
              ConfigLine(label: "Orca settings", value: model.resolvedSettingsPath)
              ConfigLine(label: "Bot filter", value: model.settingsSummary.botFilter?.isEmpty == false ? model.settingsSummary.botFilter! : "All bots")
              ConfigLine(label: "Needs input", value: model.includeWorkerQuestions ? "Dispatcher + worker inbox" : "Dispatcher only")
            }
            ConfigLine(label: "Slots", value: model.snapshot.slotsConfigured ? "\(model.snapshot.slotsRunning)/\(model.snapshot.effectiveMaxSlots) running" : "Not configured")
          }
        }

        Divider().overlay(palette.divider)

        HStack {
          VStack(alignment: .leading, spacing: 1) {
            Text("Launch at login")
              .font(.system(size: 12.5, weight: .medium))
              .foregroundStyle(palette.primaryText)
            Text("Start automatically in your menu bar")
              .font(.system(size: 10.5))
              .foregroundStyle(palette.tertiaryText)
          }
          Spacer()
          Toggle(
            "Launch at login",
            isOn: Binding(
              get: { model.launchAtLogin },
              set: { model.setLaunchAtLogin($0) }
            )
          )
          .labelsHidden()
          .toggleStyle(.switch)
          .tint(palette.accentBlue)
        }

        if let loginError = model.launchAtLoginError {
          Text(loginError)
            .font(.system(size: 10.5))
            .foregroundStyle(palette.warning)
        }

        Divider().overlay(palette.divider)

        Button {
          model.openPrimaryTarget()
        } label: {
          HStack {
            Image(systemName: model.effectiveSourceMode == .claude ? "folder" : "arrow.up.forward.app")
              .font(.system(size: 12, weight: .medium))
            Text(model.effectiveSourceMode == .claude ? "Open ~/.claude folder" : "Open HUD in Orca")
              .font(.system(size: 12.5, weight: .medium))
            Spacer()
            Image(systemName: "chevron.right")
              .font(.system(size: 10, weight: .semibold))
              .foregroundStyle(palette.tertiaryText)
          }
          .foregroundStyle(palette.primaryText)
          .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
      }
    }
  }
}

private struct ConfigLine: View {
  @Environment(\.colorScheme) private var colorScheme
  let label: String
  let value: String

  var body: some View {
    let palette = HudPalette(scheme: colorScheme)
    VStack(alignment: .leading, spacing: 1) {
      Text(label)
        .font(.system(size: 10, weight: .semibold))
        .foregroundStyle(palette.tertiaryText)
      Text(value)
        .font(.system(size: 10.5, design: .monospaced))
        .foregroundStyle(palette.secondaryText)
        .lineLimit(1)
        .truncationMode(.middle)
    }
  }
}
