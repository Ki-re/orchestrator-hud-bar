import Foundation

// MARK: - Navigation & Preferences

nonisolated enum AgentBrand: String, CaseIterable, Equatable, Sendable {
  case claude
  case antigravity
  case codex
  case opencode
  case gemini
  case cursor
  case copilot
  case deepseek
  case pi
  case aider
  case amp
  case windsurf

  var displayName: String {
    switch self {
    case .claude: "Claude"
    case .antigravity: "Antigravity"
    case .codex: "Codex"
    case .opencode: "OpenCode"
    case .gemini: "Gemini"
    case .cursor: "Cursor"
    case .copilot: "Copilot"
    case .deepseek: "DeepSeek"
    case .pi: "Pi"
    case .aider: "Aider"
    case .amp: "Amp"
    case .windsurf: "Windsurf"
    }
  }

  private static func matchesToken(_ value: String, _ token: String) -> Bool {
    if value == token { return true }
    let separators: [String] = ["-", "_", " ", "/"]
    for sep in separators {
      if value.hasPrefix(token + sep) || value.hasSuffix(sep + token) {
        return true
      }
      if value.contains(sep + token + sep) {
        return true
      }
    }
    return false
  }

  static func match(_ raw: String?) -> AgentBrand? {
    guard let normalized = raw?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased(),
          !normalized.isEmpty else {
      return nil
    }
    if normalized.contains("claude") || normalized.contains("anthropic") {
      return .claude
    }
    if normalized.contains("antigravity") || matchesToken(normalized, "agy") {
      return .antigravity
    }
    if normalized.contains("opencode") || normalized.contains("open-code") || normalized.contains("open_code") {
      return .opencode
    }
    if normalized.contains("codex") || normalized.contains("openai") || matchesToken(normalized, "gpt") {
      return .codex
    }
    if normalized.contains("gemini") {
      return .gemini
    }
    if normalized.contains("cursor") {
      return .cursor
    }
    if normalized.contains("copilot") {
      return .copilot
    }
    if normalized.contains("deepseek") || matchesToken(normalized, "dsh") {
      return .deepseek
    }
    if normalized.contains("windsurf") || normalized.contains("codeium") {
      return .windsurf
    }
    if normalized.contains("aider") {
      return .aider
    }
    if matchesToken(normalized, "amp") {
      return .amp
    }
    if matchesToken(normalized, "pi") {
      return .pi
    }
    return nil
  }
}

nonisolated enum HudAlertTone: Equatable, Sendable {
  case normal
  case attention
  case problem
}

nonisolated enum HudDataSourceMode: String, CaseIterable, Identifiable, Sendable {
  case orca
  case claude
  case both

  var id: String { rawValue }

  var label: String {
    switch self {
    case .orca: "Orca"
    case .claude: "Claude"
    case .both: "Both"
    }
  }
}

nonisolated enum HudTab: String, CaseIterable, Identifiable, Sendable {
  case tasks
  case agents
  case watchers
  case schedules
  case slots

  var id: String { rawValue }

  var symbolName: String {
    switch self {
    case .tasks: "checklist"
    case .agents: "cpu"
    case .watchers: "eye"
    case .schedules: "clock"
    case .slots: "square.grid.2x2"
    }
  }

  var title: String {
    switch self {
    case .tasks: "Tasks"
    case .agents: "Agents"
    case .watchers: "Watchers"
    case .schedules: "Schedules"
    case .slots: "Slots"
    }
  }

  var sectionHeader: String {
    switch self {
    case .tasks: "TASKS"
    case .agents: "AGENTS"
    case .watchers: "PR WATCHERS"
    case .schedules: "SCHEDULES"
    case .slots: "SLOTS"
    }
  }
}

nonisolated enum TaskFilterChip: String, CaseIterable, Identifiable, Sendable {
  case all
  case attention
  case active
  case waiting
  case queued

  var id: String { rawValue }

  var label: String {
    switch self {
    case .all: "All"
    case .attention: "Input"
    case .active: "Active"
    case .waiting: "Waiting"
    case .queued: "Queued"
    }
  }
}

nonisolated enum AgentFilterChip: String, CaseIterable, Identifiable, Sendable {
  case all
  case working
  case input
  case waiting
  case scheduled

  var id: String { rawValue }

  var label: String {
    switch self {
    case .all: "All"
    case .working: "Working"
    case .input: "Input"
    case .waiting: "Waiting"
    case .scheduled: "Later"
    }
  }
}

nonisolated enum HudAppearance: String, CaseIterable, Identifiable, Sendable {
  case dark
  case system
  case light

  var id: String { rawValue }

  var label: String {
    switch self {
    case .dark: "Dark"
    case .system: "System"
    case .light: "Light"
    }
  }
}

// MARK: - Structured Questions

nonisolated struct HudItemQuestionChoice: Equatable, Sendable {
  let label: String
  let detail: String?
  let recommended: Bool

  init(label: String, detail: String? = nil, recommended: Bool) {
    self.label = label
    self.detail = detail
    self.recommended = recommended
  }
}

nonisolated struct HudItemPrompt: Equatable, Sendable {
  let prompt: String
  let options: [HudItemQuestionChoice]
}

nonisolated struct HudItemQuestion: Equatable, Sendable {
  let context: String?
  let prompts: [HudItemPrompt]
}

nonisolated struct HudQuestion: Identifiable, Equatable, Sendable {
  let id: String
  let sender: String
  let subject: String
  let body: String
  let options: [String]
  let runId: String?
  let taskId: String?
  let dispatchId: String?
  var itemId: String?
  let createdAt: Date?

  var displaySubject: String {
    if subject.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() != "question" {
      return subject
    }
    let firstLine = body
      .trimmingCharacters(in: .whitespacesAndNewlines)
      .split(separator: "\n", maxSplits: 1, omittingEmptySubsequences: false)
      .first
      .map { String($0).replacingOccurrences(of: #"^[#>*\s\d.\-]+"#, with: "", options: .regularExpression).trimmingCharacters(in: .whitespaces) } ?? ""
    if firstLine.isEmpty { return "Decision needed" }
    if firstLine.count <= 96 { return firstLine }
    return String(firstLine.prefix(95)).trimmingCharacters(in: .whitespaces) + "…"
  }
}

// MARK: - Core Entities

nonisolated struct HudChat: Decodable, Sendable {
  let id: String
}

nonisolated struct HudText: Decodable, Sendable {
  let text: String?
}

nonisolated struct HudLink: Decodable, Sendable {
  let kind: String?
  let ref: String?
  let url: String?
  let href: String?
  let link: String?
  let value: String?
  let id: String?
  let latest: String?
}

nonisolated struct HudItem: Identifiable, Sendable {
  let uid: String?
  let number: Int?
  var bot: String
  let title: String
  let status: String
  let note: String?
  let latestComment: String?
  let wait: HudText?
  let question: HudText?
  let chat: HudChat?
  let links: [HudLink]?
  var updatedAt: Date?
  var scheduledFor: Date?
  var prUrls: [String]
  var issueKey: String?
  var issueUrl: String?
  var dispatchIds: [String]
  var automationIds: [String]
  var itemQuestion: HudItemQuestion?
  var questionIds: [String]
  var stalled: Bool
  var stallMinutes: Int
  var stallReason: String?
  var workingDirectory: String?
  var resumeSessionId: String?

  init(
    uid: String?,
    number: Int?,
    bot: String = "bot",
    title: String,
    status: String,
    note: String?,
    latestComment: String? = nil,
    wait: HudText?,
    question: HudText?,
    chat: HudChat?,
    links: [HudLink]?,
    updatedAt: Date? = nil,
    scheduledFor: Date? = nil,
    prUrls: [String] = [],
    issueKey: String? = nil,
    issueUrl: String? = nil,
    dispatchIds: [String] = [],
    automationIds: [String] = [],
    itemQuestion: HudItemQuestion? = nil,
    questionIds: [String] = [],
    stalled: Bool = false,
    stallMinutes: Int = 0,
    stallReason: String? = nil,
    workingDirectory: String? = nil,
    resumeSessionId: String? = nil
  ) {
    self.uid = uid
    self.number = number
    self.bot = bot
    self.title = title
    self.status = status
    self.note = note
    self.latestComment = latestComment
    self.wait = wait
    self.question = question
    self.chat = chat
    self.links = links
    self.updatedAt = updatedAt
    self.scheduledFor = scheduledFor
    self.prUrls = prUrls
    self.issueKey = issueKey
    self.issueUrl = issueUrl
    self.dispatchIds = dispatchIds
    self.automationIds = automationIds
    self.itemQuestion = itemQuestion
    self.questionIds = questionIds
    self.stalled = stalled
    self.stallMinutes = stallMinutes
    self.stallReason = stallReason
    self.workingDirectory = workingDirectory
    self.resumeSessionId = resumeSessionId
  }

  var id: String { uid ?? number.map(String.init) ?? title }
  var showIdentifier: String { number.map(String.init) ?? uid ?? title }
  var linkKey: String { "\(bot):\(id)" }
  var normalizedStatus: String {
    let raw = status.replacingOccurrences(of: "_", with: "-").replacingOccurrences(of: " ", with: "-").lowercased()
    switch raw {
    case "needs-you", "needsyou", "blocked", "attention": return "needs-you"
    case "in-progress", "inprogress", "active", "working": return "in-progress"
    case "waiting", "paused": return "waiting"
    case "done", "closed", "completed": return "done"
    case "canceled", "cancelled", "dropped": return "canceled"
    default: return "planned"
    }
  }
  var needsInput: Bool { normalizedStatus == "needs-you" || !questionIds.isEmpty }
  var isActive: Bool { !stalled && !needsInput && normalizedStatus == "in-progress" }
  var isScheduled: Bool { !stalled && !needsInput && normalizedStatus == "waiting" && scheduledFor != nil }
  var isWaiting: Bool { !stalled && !needsInput && normalizedStatus == "waiting" && scheduledFor == nil }
  var isQueued: Bool { !stalled && !needsInput && normalizedStatus == "planned" }
  var isClosed: Bool { normalizedStatus == "done" || normalizedStatus == "canceled" }
  var detail: String? { stallReason ?? note ?? wait?.text ?? question?.text ?? latestComment }
  var chatId: String? { chat?.id }
  var statusLabel: String {
    if stalled { return "Stalled \(stallMinutes)m" }
    if needsInput { return "Needs input" }
    if isScheduled { return "Scheduled" }
    if normalizedStatus == "in-progress" { return "In progress" }
    if normalizedStatus == "waiting" { return "Waiting" }
    if normalizedStatus == "done" { return "Done" }
    if normalizedStatus == "canceled" { return "Canceled" }
    return "Queued"
  }
  var sortRank: Int {
    if stalled { return 0 }
    if needsInput { return 1 }
    if normalizedStatus == "in-progress" { return 2 }
    if isScheduled { return 3 }
    if isWaiting { return 4 }
    if isQueued { return 5 }
    return 6
  }
}

nonisolated extension HudItem: Decodable {
  private nonisolated enum CodingKeys: String, CodingKey {
    case uid, number, id, bot, botName, title, summary, status, state
    case note, latestComment, lastComment, wait, waitingOn, question, chat, links
    case updatedAt, lastActivityAt, changedAt, modifiedAt, createdAt, snoozedUntil
    case pr, prUrl, issueUrl
  }

  nonisolated init(from decoder: Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    let rawUid = try container.decodeIfPresent(String.self, forKey: .uid)
      ?? container.decodeIfPresent(String.self, forKey: .id)
    let rawNumber = try container.decodeIfPresent(Int.self, forKey: .number)
    let fallbackId = rawUid ?? rawNumber.map(String.init)
    let botValue = try container.decodeIfPresent(String.self, forKey: .bot)
      ?? container.decodeIfPresent(String.self, forKey: .botName)
      ?? "bot"
    let titleValue = try container.decodeIfPresent(String.self, forKey: .title)
      ?? container.decodeIfPresent(String.self, forKey: .summary)
      ?? fallbackId.map { "Item \($0)" }
      ?? "Untitled task"
    let statusValue = try container.decodeIfPresent(String.self, forKey: .status)
      ?? container.decodeIfPresent(String.self, forKey: .state)
      ?? "planned"
    let waitValue = try? container.decodeIfPresent(HudText.self, forKey: .wait)
    let questionTextObj = try? container.decodeIfPresent(HudText.self, forKey: .question)
    let questionString = try? container.decodeIfPresent(String.self, forKey: .question)
    let waitingOn = try container.decodeIfPresent(String.self, forKey: .waitingOn)
    let noteValue = try container.decodeIfPresent(String.self, forKey: .note)
      ?? waitValue?.text
      ?? waitingOn
      ?? questionString
      ?? questionTextObj?.text
    let commentString = try? container.decodeIfPresent(String.self, forKey: .latestComment)
    let lastCommentString = try? container.decodeIfPresent(String.self, forKey: .lastComment)
    let chatValue = try? container.decodeIfPresent(HudChat.self, forKey: .chat)
    let linkValues = try? container.decodeIfPresent([HudLink].self, forKey: .links)

    let updatedDate = decodeFlexibleDate(from: container, keys: [.updatedAt, .lastActivityAt, .changedAt, .modifiedAt, .createdAt])
    let scheduledDate = decodeFlexibleDate(from: container, keys: [.snoozedUntil])

    var candidateStrings: [String] = []
    var prSet: [String] = []
    var dispatches: [String] = []
    var automations: [String] = []
    var explicitIssue = safeHttpURLString(try container.decodeIfPresent(String.self, forKey: .issueUrl))

    if let prUrl = try container.decodeIfPresent(String.self, forKey: .prUrl) { candidateStrings.append(prUrl) }
    if let pr = try container.decodeIfPresent(String.self, forKey: .pr) { candidateStrings.append(pr) }
    if let noteValue { candidateStrings.append(noteValue) }
    if let comment = commentString ?? lastCommentString { candidateStrings.append(comment) }

    for link in linkValues ?? [] {
      let kind = (link.kind ?? "").lowercased()
      if let ref = link.ref ?? link.id {
        if kind == "dispatch" {
          dispatches.append(ref.replacingOccurrences(of: #"^dispatch:"#, with: "", options: .regularExpression))
          if let latest = link.latest {
            dispatches.append(latest.replacingOccurrences(of: #"^dispatch:"#, with: "", options: .regularExpression))
          }
        } else if kind == "automation" {
          automations.append(ref.replacingOccurrences(of: #"^automation:"#, with: "", options: .regularExpression))
        }
      }
      for entry in [link.ref, link.url, link.href, link.link, link.value, link.id].compactMap({ $0 }) {
        candidateStrings.append(entry)
      }
    }

    for text in candidateStrings {
      for pr in extractPrUrls(from: text) where !prSet.contains(pr) {
        prSet.append(pr)
      }
      if explicitIssue == nil {
        explicitIssue = extractIssueUrl(from: text)
      }
      for match in regexMatches(#"dispatch:([A-Za-z0-9._-]+)"#, in: text, group: 1) where !dispatches.contains(match) {
        dispatches.append(match)
      }
      for match in regexMatches(#"automation:([A-Za-z0-9._-]+)"#, in: text, group: 1) where !automations.contains(match) {
        automations.append(match)
      }
    }

    let issueKey = extractIssueKey(from: [titleValue, explicitIssue] + candidateStrings)

    self.init(
      uid: rawUid,
      number: rawNumber,
      bot: botValue,
      title: titleValue,
      status: statusValue,
      note: noteValue,
      latestComment: commentString ?? lastCommentString,
      wait: waitValue,
      question: questionTextObj,
      chat: chatValue,
      links: linkValues,
      updatedAt: updatedDate,
      scheduledFor: scheduledDate,
      prUrls: prSet,
      issueKey: issueKey,
      issueUrl: explicitIssue,
      dispatchIds: dispatches,
      automationIds: automations
    )
  }
}

nonisolated struct HudAgent: Identifiable, Sendable {
  let orcaSessionId: String?
  let paneKey: String?
  let title: String?
  let agent: String?
  let state: String
  let workspace: String?
  let branch: String?
  let stageComment: String?
  let lastMessage: String?
  let stateStartedAt: Date?
  let workingDirectory: String?
  let resumeSessionId: String?

  init(
    orcaSessionId: String?,
    paneKey: String?,
    title: String?,
    agent: String?,
    state: String,
    workspace: String?,
    branch: String? = nil,
    stageComment: String? = nil,
    lastMessage: String? = nil,
    stateStartedAt: Date? = nil,
    workingDirectory: String? = nil,
    resumeSessionId: String? = nil
  ) {
    self.orcaSessionId = orcaSessionId
    self.paneKey = paneKey
    self.title = title
    self.agent = agent
    self.state = state
    self.workspace = workspace
    self.branch = branch
    self.stageComment = stageComment
    self.lastMessage = lastMessage
    self.stateStartedAt = stateStartedAt
    self.workingDirectory = workingDirectory
    self.resumeSessionId = resumeSessionId
  }

  var id: String { orcaSessionId ?? resumeSessionId ?? paneKey ?? title ?? agent ?? "agent" }

  var normalizedState: String {
    let text = state.lowercased().replacingOccurrences(of: "_", with: "-").replacingOccurrences(of: " ", with: "-")
    switch text {
    case "working", "running", "active", "busy":
      return "working"
    case "permission", "needs-input", "needs-you", "input-required", "awaiting-input", "blocked":
      return "needs-input"
    case "scheduled", "scheduled-for-later", "awaiting-schedule", "snoozed":
      return "scheduled"
    case "waiting", "paused":
      return "waiting"
    case "done", "completed", "finished":
      return "done"
    default:
      return "idle"
    }
  }

  var isWorking: Bool { normalizedState == "working" }
  var needsInput: Bool { normalizedState == "needs-input" }
  var isWaiting: Bool { normalizedState == "waiting" }
  var isScheduled: Bool { normalizedState == "scheduled" }
  var displayTitle: String { title ?? workspace ?? agent ?? "Agent" }
  var stateLabel: String {
    switch normalizedState {
    case "needs-input": "Needs input"
    case "working": "Working"
    case "waiting": "Waiting"
    case "scheduled": "Scheduled"
    case "done": "Done"
    default: "Idle"
    }
  }
  var sortRank: Int {
    switch normalizedState {
    case "needs-input": 0
    case "waiting": 1
    case "working": 2
    case "scheduled": 3
    case "done": 4
    default: 5
    }
  }
}

nonisolated extension HudAgent: Decodable {
  private nonisolated enum CodingKeys: String, CodingKey {
    case orcaSessionId, sessionId, paneKey, terminalId, handle, title, agent, provider, state, mainAgentState
    case workspace, workspaceName, branch, stageComment, comment, lastAssistantMessage, lastSaid
    case updatedAt, stateStartedAt, lastActivityAt
  }

  nonisolated init(from decoder: Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    self.init(
      orcaSessionId: try container.decodeIfPresent(String.self, forKey: .orcaSessionId)
        ?? container.decodeIfPresent(String.self, forKey: .sessionId)
        ?? container.decodeIfPresent(String.self, forKey: .terminalId)
        ?? container.decodeIfPresent(String.self, forKey: .handle),
      paneKey: try container.decodeIfPresent(String.self, forKey: .paneKey),
      title: try container.decodeIfPresent(String.self, forKey: .title),
      agent: try container.decodeIfPresent(String.self, forKey: .agent)
        ?? container.decodeIfPresent(String.self, forKey: .provider),
      state: try container.decodeIfPresent(String.self, forKey: .state)
        ?? container.decodeIfPresent(String.self, forKey: .mainAgentState)
        ?? "idle",
      workspace: try container.decodeIfPresent(String.self, forKey: .workspace)
        ?? container.decodeIfPresent(String.self, forKey: .workspaceName),
      branch: try container.decodeIfPresent(String.self, forKey: .branch),
      stageComment: try container.decodeIfPresent(String.self, forKey: .stageComment)
        ?? container.decodeIfPresent(String.self, forKey: .comment),
      lastMessage: try container.decodeIfPresent(String.self, forKey: .lastAssistantMessage)
        ?? container.decodeIfPresent(String.self, forKey: .lastSaid),
      stateStartedAt: decodeFlexibleDate(from: container, keys: [.updatedAt, .stateStartedAt, .lastActivityAt])
    )
  }
}

nonisolated struct HudTrigger: Decodable, Sendable {
  let source: String?
  let event: String?
}

nonisolated struct HudOnce: Decodable, Sendable {
  let by: Double?
}

nonisolated struct HudAgentSetup: Decodable, Sendable {
  let agent: String?
}

nonisolated struct HudBot: Decodable, Sendable {
  let agentSetup: HudAgentSetup?
}

nonisolated struct HudAutomation: Decodable, Identifiable, Sendable {
  let id: String
  let name: String
  let agentId: String?
  let rrule: String?
  let on: [HudTrigger]?
  let once: HudOnce?
  let nextRunAt: Double?
  let lastRunAt: Double?
  let enabled: Bool?
  let bot: HudBot?

  var isWatcher: Bool { !(on ?? []).isEmpty }
  var agent: String { agentId ?? bot?.agentSetup?.agent ?? "agent" }
  var isEnabled: Bool { enabled ?? true }
  var schedule: String { rrule ?? (once == nil ? "Event" : "Once") }
  var deadline: Date? {
    guard let milliseconds = nextRunAt ?? once?.by else { return nil }
    return normalizeTimestamp(milliseconds)
  }
  var triggers: [String] {
    let events = (on ?? []).compactMap { $0.event ?? $0.source }
    var unique: [String] = []
    for event in events {
      let label = event.replacingOccurrences(of: "_", with: " ")
      if !unique.contains(label) { unique.append(label) }
    }
    return unique
  }
  var triggerLabel: String {
    let list = triggers
    guard !list.isEmpty else { return "Event" }
    let head = list.prefix(3).joined(separator: " · ")
    return list.count > 3 ? "\(head) +\(list.count - 3)" : head
  }
}

nonisolated struct HudSlot: Identifiable, Sendable {
  let n: Int?
  let project: String?
  let state: String
  let holder: String?
  let issue: String?
  let base: Bool?
  var displayLabel: String?
  var issueKey: String?
  var issueUrl: String?

  init(
    n: Int?,
    project: String?,
    state: String,
    holder: String?,
    issue: String?,
    base: Bool?,
    displayLabel: String? = nil,
    issueKey: String? = nil,
    issueUrl: String? = nil
  ) {
    self.n = n
    self.project = project
    self.state = state
    self.holder = holder
    self.issue = issue
    self.base = base
    self.displayLabel = displayLabel
    self.issueKey = issueKey ?? extractIssueKey(from: [issue, holder])
    self.issueUrl = issueUrl ?? issue.flatMap(extractIssueUrl(from:))
  }

  var id: String { project ?? n.map { "s\($0)" } ?? "slot" }
  var displayNumber: String {
    if let displayLabel, !displayLabel.isEmpty { return displayLabel }
    if let n { return String(n) }
    if let project, let suffix = project.range(of: #"\d+$"#, options: .regularExpression) {
      return String(Int(project[suffix]) ?? 0)
    }
    return project ?? "—"
  }
  var isRunning: Bool {
    let s = state.lowercased()
    return s.range(of: #"\b(running|up|active|healthy|started)\b"#, options: .regularExpression) != nil
  }
  var isReserved: Bool {
    let s = state.lowercased()
    let h = (holder ?? "").lowercased()
    return base == true || h == "base" || s.contains("base") || s.contains("reserved")
  }
  var isHeld: Bool {
    if isReserved { return false }
    let s = state.lowercased()
    if s.range(of: #"\b(held|claimed|busy|locked|in-use)\b"#, options: .regularExpression) != nil {
      return true
    }
    guard let h = holder?.trimmingCharacters(in: .whitespaces).lowercased(), !h.isEmpty else { return false }
    return !["free", "available", "none", "-"].contains(h)
  }
  var stateSummary: String {
    if isRunning && isReserved { return "Running · Reserved" }
    if isRunning { return "Running" }
    if isReserved { return "Reserved" }
    if isHeld { return "Held" }
    return state.capitalized
  }
}

nonisolated extension HudSlot: Decodable {
  private nonisolated enum CodingKeys: String, CodingKey {
    case n, slot, name, project, id, state, status, holder, owner, lease, issue, task, branch, base
  }

  nonisolated init(from decoder: Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    let number = try container.decodeIfPresent(Int.self, forKey: .n)
    let name = try container.decodeIfPresent(String.self, forKey: .slot)
      ?? container.decodeIfPresent(String.self, forKey: .name)
      ?? container.decodeIfPresent(String.self, forKey: .project)
      ?? container.decodeIfPresent(String.self, forKey: .id)
    let state = try container.decodeIfPresent(String.self, forKey: .state)
      ?? container.decodeIfPresent(String.self, forKey: .status)
      ?? "unknown"
    let holder = try container.decodeIfPresent(String.self, forKey: .holder)
      ?? container.decodeIfPresent(String.self, forKey: .owner)
      ?? container.decodeIfPresent(String.self, forKey: .lease)
    let issue = try container.decodeIfPresent(String.self, forKey: .issue)
      ?? container.decodeIfPresent(String.self, forKey: .task)
      ?? container.decodeIfPresent(String.self, forKey: .branch)
    let base = try container.decodeIfPresent(Bool.self, forKey: .base)
    self.init(n: number, project: name, state: state, holder: holder, issue: issue, base: base)
  }
}

nonisolated struct HudSettings: Decodable, Sendable {
  let botFilter: String?
  let pollIntervalSeconds: Int?
  let stallThresholdMinutes: Int?
  let includeWorkerQuestions: Bool?
  let slotCommand: String?
  let slotWorkingDir: String?
  let maxSlots: Int?
  let issueUrlTemplate: String?

  static let defaults = HudSettings(
    botFilter: nil,
    pollIntervalSeconds: nil,
    stallThresholdMinutes: nil,
    includeWorkerQuestions: nil,
    slotCommand: nil,
    slotWorkingDir: nil,
    maxSlots: nil,
    issueUrlTemplate: nil
  )
}

nonisolated struct HudSnapshot: Sendable {
  var items: [HudItem]
  var questions: [HudQuestion]
  var agents: [HudAgent]
  var automations: [HudAutomation]
  var slots: [HudSlot]
  var maxSlots: Int
  var slotsConfigured: Bool
  var slotsError: String?

  init(
    items: [HudItem],
    questions: [HudQuestion] = [],
    agents: [HudAgent],
    automations: [HudAutomation],
    slots: [HudSlot],
    maxSlots: Int,
    slotsConfigured: Bool = false,
    slotsError: String? = nil
  ) {
    self.items = items
    self.questions = questions
    self.agents = agents
    self.automations = automations
    self.slots = slots
    self.maxSlots = maxSlots
    self.slotsConfigured = slotsConfigured || !slots.isEmpty
    self.slotsError = slotsError
  }

  static let empty = HudSnapshot(items: [], questions: [], agents: [], automations: [], slots: [], maxSlots: 0)

  var unlinkedQuestions: [HudQuestion] { questions.filter { $0.itemId == nil } }
  var stalled: Int { items.filter(\.stalled).count }
  var needsYou: Int { items.filter(\.needsInput).count + unlinkedQuestions.count }
  var attentionCount: Int { stalled + needsYou }
  var inProgress: Int { items.filter(\.isActive).count }
  var working: Int { agents.filter(\.isWorking).count }
  var waiting: Int { items.filter(\.isWaiting).count }
  var scheduled: Int { items.filter(\.isScheduled).count }
  var queued: Int { items.filter(\.isQueued).count }
  var watchers: [HudAutomation] { automations.filter(\.isWatcher) }
  var schedules: [HudAutomation] { automations.filter { !$0.isWatcher } }
  var slotsRunning: Int { slots.filter(\.isRunning).count }
  var effectiveMaxSlots: Int { maxSlots > 0 ? maxSlots : slots.count }

  var firstAttentionItem: HudItem? {
    items.first(where: { $0.stalled || $0.needsInput })
  }

  func badgeCount(for tab: HudTab) -> Int {
    switch tab {
    case .tasks: items.filter { !$0.isClosed }.count + unlinkedQuestions.count
    case .agents: agents.count
    case .watchers: watchers.count
    case .schedules: schedules.count
    case .slots: slots.count
    }
  }

  static var demo: HudSnapshot {
    let now = Date()
    let q = HudItemQuestion(
      context: """
      **APP-42 — Add rate limiter middleware**
      Adds token-bucket throttling across public API and worker endpoints to prevent burst traffic from exhausting DB connections.

      **Recommendation:** **Soft warn first** — lets us measure real burst traffic in staging before enforcing 429s.

      **Key points**
      - Middleware hooks into gateway and async worker ingress
      - Emits per-key metrics without blocking existing clients in warn mode
      - Unit and integration tests pass on slot 2
      """,
      prompts: [
        HudItemPrompt(
          prompt: "Rollout mode for burst limits?",
          options: [
            HudItemQuestionChoice(label: "Soft warn first", detail: "Log burst violations for 48h before blocking", recommended: true),
            HudItemQuestionChoice(label: "Enforce immediately", detail: "Return HTTP 429 as soon as deploy lands", recommended: false)
          ]
        ),
        HudItemPrompt(
          prompt: "Include per-IP fallback?",
          options: [
            HudItemQuestionChoice(label: "API key only", detail: "Avoids false positives behind shared corporate NATs", recommended: true),
            HudItemQuestionChoice(label: "API key + IP", detail: "Adds stricter fallback for unauthenticated calls", recommended: false)
          ]
        )
      ]
    )

    let items: [HudItem] = [
      HudItem(
        uid: "demo-1",
        number: 42,
        bot: "lead-bot",
        title: "APP-42 Add rate limiter middleware",
        status: "needs_you",
        note: "Choose rollout strategy before staging deploy",
        wait: nil,
        question: nil,
        chat: HudChat(id: "chat-demo-42"),
        links: nil,
        updatedAt: now.addingTimeInterval(-360),
        prUrls: ["https://github.com/acme/api/pull/88"],
        issueKey: "APP-42",
        issueUrl: "https://linear.app/acme/issue/APP-42",
        itemQuestion: q
      ),
      HudItem(
        uid: "demo-2",
        number: 51,
        bot: "worker-bot",
        title: "APP-51 Stabilize retry queue backoff",
        status: "in_progress",
        note: "Running integration tests on slot 2",
        wait: nil,
        question: nil,
        chat: HudChat(id: "chat-demo-51"),
        links: nil,
        updatedAt: now.addingTimeInterval(-120),
        prUrls: ["https://github.com/acme/api/pull/91"],
        issueKey: "APP-51",
        issueUrl: "https://linear.app/acme/issue/APP-51"
      ),
      HudItem(
        uid: "demo-3",
        number: 39,
        bot: "lead-bot",
        title: "APP-39 Cache invalidation sweep",
        status: "planned",
        note: "Ready to claim next free slot",
        wait: nil,
        question: nil,
        chat: nil,
        links: nil,
        updatedAt: now.addingTimeInterval(-1800),
        issueKey: "APP-39",
        issueUrl: "https://linear.app/acme/issue/APP-39"
      ),
      HudItem(
        uid: "demo-4",
        number: 47,
        bot: "review-bot",
        title: "APP-47 Audit webhook signature errors",
        status: "waiting",
        note: "Waiting on CI review checks",
        wait: nil,
        question: nil,
        chat: nil,
        links: nil,
        updatedAt: now.addingTimeInterval(-900),
        scheduledFor: now.addingTimeInterval(2400),
        issueKey: "APP-47",
        issueUrl: "https://linear.app/acme/issue/APP-47"
      )
    ]

    let agents: [HudAgent] = [
      HudAgent(
        orcaSessionId: "demo-a1",
        paneKey: nil,
        title: "APP-51 Retry queue tests",
        agent: "antigravity",
        state: "working",
        workspace: "slot-2",
        branch: "feat/retry-backoff",
        stageComment: "Verifying backoff jitter edge cases",
        stateStartedAt: now.addingTimeInterval(-240)
      ),
      HudAgent(
        orcaSessionId: "demo-a2",
        paneKey: nil,
        title: "APP-42 Rollout check",
        agent: "claude",
        state: "needs-input",
        workspace: "slot-1",
        branch: "feat/rate-limiter",
        stageComment: "Waiting on rollout decision",
        stateStartedAt: now.addingTimeInterval(-360)
      ),
      HudAgent(
        orcaSessionId: "demo-a3",
        paneKey: nil,
        title: "PR #88 review watcher",
        agent: "opencode",
        state: "scheduled",
        workspace: "slot-4",
        branch: "main",
        stageComment: "Re-checks after CI finishes",
        stateStartedAt: now.addingTimeInterval(-600)
      )
    ]

    let automations: [HudAutomation] = [
      HudAutomation(
        id: "demo-w1",
        name: "PR acme/api#88",
        agentId: "antigravity",
        rrule: nil,
        on: [HudTrigger(source: "github", event: "ci_finished"), HudTrigger(source: "github", event: "review")],
        once: HudOnce(by: now.addingTimeInterval(14_400).timeIntervalSince1970 * 1000),
        nextRunAt: nil,
        lastRunAt: nil,
        enabled: true,
        bot: nil
      ),
      HudAutomation(
        id: "demo-s1",
        name: "Weekday sweep",
        agentId: "claude",
        rrule: "30 9 * * 1-5",
        on: nil,
        once: nil,
        nextRunAt: now.addingTimeInterval(43_200).timeIntervalSince1970 * 1000,
        lastRunAt: nil,
        enabled: true,
        bot: nil
      )
    ]

    let slots = assignDisplayLabels([
      HudSlot(n: 1, project: "dev-stack", state: "running", holder: "base", issue: "Shared base", base: true),
      HudSlot(n: 2, project: "dev-stack-2", state: "running", holder: "worker-bot", issue: "APP-51", base: false),
      HudSlot(n: 3, project: "dev-stack-3", state: "parked", holder: nil, issue: nil, base: false),
      HudSlot(n: 4, project: "dev-stack-4", state: "parked", holder: "lead-bot", issue: "APP-42", base: false),
      HudSlot(n: 5, project: "dev-stack-5", state: "parked", holder: nil, issue: nil, base: false),
      HudSlot(n: 6, project: "dev-stack-6", state: "parked", holder: nil, issue: nil, base: false),
      HudSlot(n: 7, project: "dev-stack-7", state: "parked", holder: nil, issue: nil, base: false),
      HudSlot(n: 8, project: "dev-stack-8", state: "parked", holder: nil, issue: nil, base: true),
      HudSlot(n: 9, project: "dev-stack-9", state: "parked", holder: nil, issue: nil, base: false)
    ])

    return HudSnapshot(
      items: items,
      questions: [],
      agents: agents,
      automations: automations,
      slots: slots,
      maxSlots: 9,
      slotsConfigured: true
    )
  }

  static var claudeDemo: HudSnapshot {
    let now = Date()
    let askQuestion = HudItemQuestion(
      context: nil,
      prompts: [
        HudItemPrompt(
          prompt: "Which caching strategy should api-service use for auth checks?",
          options: [
            HudItemQuestionChoice(label: "TTL 60s in-memory (recommended)", recommended: true),
            HudItemQuestionChoice(label: "Redis shared cache", recommended: false)
          ]
        )
      ]
    )

    let items: [HudItem] = [
      HudItem(
        uid: "claude-session-demo-1",
        number: nil,
        bot: "claude",
        title: "api-service",
        status: "needs_you",
        note: "Waiting on your choice for auth cache strategy",
        wait: nil,
        question: nil,
        chat: nil,
        links: nil,
        updatedAt: now.addingTimeInterval(-180),
        issueKey: "APP-42",
        issueUrl: "https://linear.app/acme/issue/APP-42",
        itemQuestion: askQuestion,
        workingDirectory: "/Users/dev/projects/api-service",
        resumeSessionId: "sess-api-42"
      ),
      HudItem(
        uid: "claude-session-demo-2",
        number: nil,
        bot: "claude",
        title: "APP-58 Refactor webhook retries",
        status: "in_progress",
        note: "Running Bash…",
        wait: nil,
        question: nil,
        chat: nil,
        links: nil,
        updatedAt: now.addingTimeInterval(-45),
        issueKey: "APP-58",
        issueUrl: "https://linear.app/acme/issue/APP-58",
        workingDirectory: "/Users/dev/projects/web-client",
        resumeSessionId: "sess-web-58"
      ),
      HudItem(
        uid: "claude-task-demo-3",
        number: 3,
        bot: "claude",
        title: "APP-61 Add retry metrics counter",
        status: "planned",
        note: "Next in task list",
        wait: nil,
        question: nil,
        chat: nil,
        links: nil,
        updatedAt: now.addingTimeInterval(-900),
        issueKey: "APP-61",
        issueUrl: "https://linear.app/acme/issue/APP-61"
      )
    ]

    let agents: [HudAgent] = [
      HudAgent(
        orcaSessionId: nil,
        paneKey: nil,
        title: "APP-58 Refactor webhook retries",
        agent: "claude",
        state: "working",
        workspace: "web-client",
        branch: "feat/webhook-retries",
        stageComment: "Running Bash…",
        stateStartedAt: now.addingTimeInterval(-45),
        workingDirectory: "/Users/dev/projects/web-client",
        resumeSessionId: "sess-web-58"
      ),
      HudAgent(
        orcaSessionId: nil,
        paneKey: nil,
        title: "api-service",
        agent: "claude",
        state: "needs-input",
        workspace: "api-service",
        branch: "feat/auth-cache",
        stageComment: "AskUserQuestion: caching strategy",
        stateStartedAt: now.addingTimeInterval(-180),
        workingDirectory: "/Users/dev/projects/api-service",
        resumeSessionId: "sess-api-42"
      ),
      HudAgent(
        orcaSessionId: nil,
        paneKey: nil,
        title: "docs-site",
        agent: "claude",
        state: "waiting",
        workspace: "docs-site",
        branch: "main",
        stageComment: "Finished drafting migration guide",
        stateStartedAt: now.addingTimeInterval(-240),
        workingDirectory: "/Users/dev/projects/docs-site",
        resumeSessionId: "sess-docs-11"
      )
    ]

    return HudSnapshot(
      items: items,
      questions: [],
      agents: agents,
      automations: [],
      slots: [],
      maxSlots: 0,
      slotsConfigured: false
    )
  }
}

// MARK: - Envelopes & Decoders

nonisolated struct OrcaEnvelope<Value: Decodable>: Decodable {
  let result: Value
}

nonisolated struct ItemsResult: Decodable {
  let items: [HudItem]
}

nonisolated struct AgentsResult: Decodable {
  let agents: [HudAgent]
}

nonisolated struct AutomationsResult: Decodable {
  let automations: [HudAutomation]
}

nonisolated func decodeOrcaResult<Value: Decodable>(_ type: Value.Type, from data: Data) throws -> Value {
  try JSONDecoder().decode(OrcaEnvelope<Value>.self, from: data).result
}

// MARK: - Structured Question & Inbox Parsers

nonisolated func parseBotItemQuestion(from data: Data) -> HudItemQuestion? {
  guard let rootObject = try? JSONSerialization.jsonObject(with: data) else { return nil }
  let root = unwrapJSONEnvelope(rootObject)
  guard let dict = root as? [String: Any] else { return nil }

  var candidates: [Any?] = []
  let item = dict["item"] as? [String: Any]
  candidates.append(item?["ask"])
  candidates.append(item?["pendingAsk"])
  candidates.append(item?["question"])
  candidates.append(dict["ask"])
  candidates.append(dict["pendingAsk"])
  candidates.append(dict["question"])
  candidates.append(dict)

  if let events = dict["events"] as? [[String: Any]] {
    for event in events.reversed() {
      let eventData = event["data"] as? [String: Any]
      candidates.append(eventData?["ask"])
      candidates.append(eventData?["pendingAsk"])
      candidates.append(eventData?["question"])
      candidates.append(event["ask"])
      candidates.append(event["question"])
      if let text = nonEmptyString(eventData?["text"]) ?? nonEmptyString(event["text"]) {
        candidates.append(["text": text])
      }
    }
  }

  for arrayKey in ["comments", "activity"] {
    if let entries = dict[arrayKey] as? [[String: Any]] {
      for entry in entries.reversed() {
        let entryData = entry["data"] as? [String: Any]
        candidates.append(entry["ask"])
        candidates.append(entry["question"])
        candidates.append(entryData?["ask"])
        candidates.append(entryData?["question"])
      }
    }
  }

  if let asks = item?["asks"] as? [Any] {
    candidates.append(contentsOf: asks.reversed())
  }
  if let asks = dict["asks"] as? [Any] {
    candidates.append(contentsOf: asks.reversed())
  }

  var bestContext: String?
  var firstWithPrompts: HudItemQuestion?

  for candidate in candidates {
    guard let parsed = parseQuestionCandidate(candidate) else { continue }
    if bestContext == nil, let ctx = parsed.context {
      bestContext = ctx
    }
    if !parsed.prompts.isEmpty {
      if parsed.prompts.contains(where: { !$0.options.isEmpty }) {
        return HudItemQuestion(context: parsed.context ?? bestContext, prompts: parsed.prompts)
      }
      if firstWithPrompts == nil {
        firstWithPrompts = parsed
      }
    }
  }

  if let firstWithPrompts {
    return HudItemQuestion(context: firstWithPrompts.context ?? bestContext, prompts: firstWithPrompts.prompts)
  }
  if let bestContext {
    return HudItemQuestion(context: bestContext, prompts: [])
  }
  return nil
}

private nonisolated func parseQuestionCandidate(_ candidate: Any?) -> HudItemQuestion? {
  guard let direct = candidate as? [String: Any] else { return nil }
  let rec = (direct["ask"] as? [String: Any]) ?? direct

  let context = nonEmptyString(rec["context"]) ?? nonEmptyString(rec["gist"]) ?? nonEmptyString(rec["text"])
  let promptRows = (rec["questions"] as? [[String: Any]])
    ?? (rec["decisions"] as? [[String: Any]])
    ?? (rec["prompts"] as? [[String: Any]])
    ?? []

  var prompts: [HudItemPrompt] = []
  for row in promptRows {
    if let prompt = parseSinglePrompt(row) {
      prompts.append(prompt)
    }
  }

  // Flat single-question fallback: { prompt/question/text, options/choices, recommended }
  if prompts.isEmpty,
     let rawOptions = (rec["options"] as? [Any]) ?? (rec["choices"] as? [Any]),
     !rawOptions.isEmpty {
    let promptText = nonEmptyString(rec["prompt"])
      ?? nonEmptyString(rec["question"])
      ?? nonEmptyString(rec["label"])
      ?? nonEmptyString(rec["title"])
      ?? nonEmptyString(rec["text"])
      ?? "Choose an option"
    var flatRow = rec
    flatRow["prompt"] = promptText
    flatRow["options"] = rawOptions
    if let prompt = parseSinglePrompt(flatRow) {
      prompts.append(prompt)
    }
  }

  if context == nil && prompts.isEmpty { return nil }
  return HudItemQuestion(context: context, prompts: prompts)
}

private nonisolated func parseSinglePrompt(_ row: [String: Any]) -> HudItemPrompt? {
  guard let text = nonEmptyString(row["prompt"])
    ?? nonEmptyString(row["question"])
    ?? nonEmptyString(row["label"])
    ?? nonEmptyString(row["title"])
  else { return nil }

  let rawOptions = (row["options"] as? [Any]) ?? (row["choices"] as? [Any]) ?? []
  let recIndex = row["recommended"] as? Int
  let recLabel = row["recommended"] as? String
  var choices: [HudItemQuestionChoice] = []

  for (index, option) in rawOptions.enumerated() {
    if let stringOption = nonEmptyString(option) {
      let (label, detail) = splitOptionLabelAndDetail(stringOption, explicitDetail: nil)
      let recommended = (recIndex == index) || (recLabel == label) || (recLabel == stringOption)
      choices.append(HudItemQuestionChoice(label: label, detail: detail, recommended: recommended))
    } else if let optionDict = option as? [String: Any],
              let rawLabel = nonEmptyString(optionDict["label"])
                ?? nonEmptyString(optionDict["text"])
                ?? nonEmptyString(optionDict["title"]) {
      let explicitDetail = nonEmptyString(optionDict["detail"])
        ?? nonEmptyString(optionDict["description"])
        ?? nonEmptyString(optionDict["hint"])
      let (label, detail) = splitOptionLabelAndDetail(rawLabel, explicitDetail: explicitDetail)
      let explicitFlag = (optionDict["recommended"] as? Bool) == true
      let recommended = explicitFlag || (recIndex == index) || (recLabel == label) || (recLabel == rawLabel)
      choices.append(HudItemQuestionChoice(label: label, detail: detail, recommended: recommended))
    }
  }

  return HudItemPrompt(prompt: text, options: choices)
}

nonisolated func parsePendingQuestions(from data: Data) -> [HudQuestion] {
  guard let jsonObject = try? JSONSerialization.jsonObject(with: data) else { return [] }
  let unwrapped = unwrapJSONEnvelope(jsonObject)
  let rows: [[String: Any]]
  if let array = unwrapped as? [[String: Any]] {
    rows = array
  } else if let dict = unwrapped as? [String: Any] {
    rows = (dict["messages"] as? [[String: Any]])
      ?? (dict["questions"] as? [[String: Any]])
      ?? (dict["items"] as? [[String: Any]])
      ?? (dict["data"] as? [[String: Any]])
      ?? []
  } else {
    return []
  }

  var results: [HudQuestion] = []
  for rec in rows {
    let type = nonEmptyString(rec["type"])
    let status = nonEmptyString(rec["question_status"]) ?? nonEmptyString(rec["questionStatus"])
    if let status {
      if status != "pending" { continue }
    } else if type != "question" {
      continue
    }

    var payload = rec["payload"] as? [String: Any]
    if payload == nil, let payloadString = rec["payload"] as? String, let payloadData = payloadString.data(using: .utf8) {
      payload = (try? JSONSerialization.jsonObject(with: payloadData)) as? [String: Any]
    }

    guard let id = nonEmptyString(rec["id"]),
          let body = nonEmptyString(rec["body"])
            ?? nonEmptyString(rec["question"])
            ?? nonEmptyString(payload?["question"])
    else { continue }

    let fromHandle = nonEmptyString(rec["from_handle"]) ?? nonEmptyString(rec["from"])
    let toHandle = nonEmptyString(rec["to_handle"]) ?? nonEmptyString(rec["to"])
    let dispatchId = nonEmptyString(payload?["dispatchId"])
      ?? nonEmptyString(rec["dispatchId"])
      ?? fromHandle.flatMap { firstRegexMatch(#"^(?:dispatch:)?(ctx_[A-Za-z0-9._-]+)$"#, in: $0, group: 1) }
    let runId = nonEmptyString(rec["run_id"])
      ?? nonEmptyString(rec["runId"])
      ?? toHandle.flatMap { firstRegexMatch(#"^run:(run_[A-Za-z0-9._-]+)$"#, in: $0, group: 1) }

    var options: [String] = []
    if let rawOptions = (payload?["options"] as? [Any]) ?? (rec["options"] as? [Any]) {
      for option in rawOptions {
        if let str = nonEmptyString(option) {
          options.append(str)
        } else if let dict = option as? [String: Any],
                  let label = nonEmptyString(dict["label"]) ?? nonEmptyString(dict["value"]) ?? nonEmptyString(dict["text"]) {
          options.append(label)
        }
      }
    }

    let sender = fromHandle?.replacingOccurrences(of: #"^dispatch:"#, with: "", options: .regularExpression) ?? "agent"
    let createdAt = parseFlexibleTimestamp(rec["created_at"])
      ?? parseFlexibleTimestamp(rec["createdAt"])
      ?? parseFlexibleTimestamp(rec["delivered_at"])
      ?? parseFlexibleTimestamp(rec["deliveredAt"])

    results.append(HudQuestion(
      id: id,
      sender: sender,
      subject: nonEmptyString(rec["subject"]) ?? "Agent question",
      body: body,
      options: options,
      runId: runId,
      taskId: nonEmptyString(payload?["taskId"]) ?? nonEmptyString(rec["taskId"]),
      dispatchId: dispatchId,
      itemId: nil,
      createdAt: createdAt
    ))
  }
  return results
}

// MARK: - Slot Parser

nonisolated func parseSlotOutput(_ data: Data, issueUrlTemplate: String? = nil) throws -> [HudSlot] {
  let rawString = String(decoding: data, as: UTF8.self)
    .replacingOccurrences(of: #"\x1b\[[0-9;]*m"#, with: "", options: .regularExpression)
    .trimmingCharacters(in: .whitespacesAndNewlines)
  guard !rawString.isEmpty else { return [] }

  var parsed: [HudSlot] = []
  if rawString.hasPrefix("[") || rawString.hasPrefix("{") {
    if let jsonData = rawString.data(using: .utf8) {
      if rawString.hasPrefix("["), let list = try? JSONDecoder().decode([HudSlot].self, from: jsonData) {
        parsed = list
      } else if let wrapped = try? JSONDecoder().decode(SlotEnvelope.self, from: jsonData) {
        parsed = wrapped.slots
      }
    }
  }

  if parsed.isEmpty && !rawString.hasPrefix("[") && !rawString.hasPrefix("{") {
    let lines = rawString
      .components(separatedBy: .newlines)
      .map { $0.trimmingCharacters(in: .whitespaces) }
      .filter { !$0.isEmpty }
    var headerSeen = false
    for line in lines {
      if line.range(of: #"^[-=+─│┌┐└┘├┤┬┴┼\s]+$"#, options: .regularExpression) != nil { continue }
      let cols = splitTableColumns(line)
      if cols.count < 2 { continue }
      let firstLower = cols[0].lowercased()
      if !headerSeen && ["slot", "stack", "name", "#"].contains(firstLower) {
        headerSeen = true
        continue
      }
      if line.range(of: #"^(total|summary|running:|note:)"#, options: [.regularExpression, .caseInsensitive]) != nil { continue }
      let holder = cols.count > 2 && cols[2] != "-" ? cols[2] : nil
      let taskParts = cols.dropFirst(3).filter { $0 != "-" }
      let issue = taskParts.isEmpty ? nil : taskParts.joined(separator: " · ")
      parsed.append(HudSlot(n: nil, project: cols[0], state: cols[1], holder: holder, issue: issue, base: nil))
    }
  }

  let labeled = assignDisplayLabels(parsed)
  return labeled.map { slot in
    var copy = slot
    copy.issueKey = copy.issueKey ?? extractIssueKey(from: [copy.issue, copy.holder])
    copy.issueUrl = resolveIssueUrl(explicit: copy.issueUrl, key: copy.issueKey, template: issueUrlTemplate)
    return copy
  }
}

private nonisolated struct SlotEnvelope: Decodable {
  let slots: [HudSlot]
}

nonisolated func assignDisplayLabels(_ slots: [HudSlot]) -> [HudSlot] {
  let names = slots.compactMap(\.project)
  return slots.map { slot in
    var copy = slot
    if let n = slot.n {
      copy.displayLabel = String(n)
    } else if let name = slot.project,
              let range = name.range(of: #"\d+$"#, options: .regularExpression),
              let value = Int(name[range]) {
      copy.displayLabel = String(value)
    } else if let name = slot.project {
      let hasNumberedSibling = names.contains { other in
        other != name &&
          other.range(of: #"\d+$"#, options: .regularExpression) != nil &&
          (other.hasPrefix("\(name)-") || other.hasPrefix("\(name)_"))
      }
      copy.displayLabel = hasNumberedSibling ? "1" : name
    } else {
      copy.displayLabel = "—"
    }
    return copy
  }
}

// MARK: - Linking, Stall Detection & URL Helpers

nonisolated func deduplicateAgents(_ agents: [HudAgent]) -> [HudAgent] {
  var result: [HudAgent] = []
  for agent in agents {
    if let idx = result.firstIndex(where: { agentsMatch($0, agent) }) {
      result[idx] = mergeAgentPair(existing: result[idx], incoming: agent)
    } else {
      result.append(agent)
    }
  }
  return result
}

private nonisolated func normalizedLower(_ value: String?) -> String? {
  guard let trimmed = value?.trimmingCharacters(in: .whitespacesAndNewlines), !trimmed.isEmpty else {
    return nil
  }
  return trimmed.lowercased()
}

private nonisolated func agentsMatch(_ a: HudAgent, _ b: HudAgent) -> Bool {
  if let aId = normalizedLower(a.orcaSessionId), let bId = normalizedLower(b.orcaSessionId), aId == bId {
    return true
  }
  if let aResume = normalizedLower(a.resumeSessionId), let bResume = normalizedLower(b.resumeSessionId), aResume == bResume {
    return true
  }
  if let aPane = normalizedLower(a.paneKey), let bPane = normalizedLower(b.paneKey), aPane == bPane {
    return true
  }
  if let aSession = normalizedLower(a.orcaSessionId),
     let bResume = normalizedLower(b.resumeSessionId),
     aSession == bResume {
    return true
  }
  if let bSession = normalizedLower(b.orcaSessionId),
     let aResume = normalizedLower(a.resumeSessionId),
     bSession == aResume {
    return true
  }
  // Never merge genuinely distinct parallel workers with conflicting session/pane IDs.
  if let aId = normalizedLower(a.orcaSessionId), let bId = normalizedLower(b.orcaSessionId), aId != bId {
    return false
  }
  if let aPane = normalizedLower(a.paneKey), let bPane = normalizedLower(b.paneKey), aPane != bPane {
    return false
  }
  if let aResume = normalizedLower(a.resumeSessionId), let bResume = normalizedLower(b.resumeSessionId), aResume != bResume {
    return false
  }
  guard let aWs = normalizedLower(a.workspace), let bWs = normalizedLower(b.workspace), aWs == bWs else {
    return false
  }
  let aBranch = normalizedLower(a.branch)
  let bBranch = normalizedLower(b.branch)
  if let aBranch, let bBranch, aBranch != bBranch {
    return false
  }
  let aProvider = normalizedLower(a.agent)
  let bProvider = normalizedLower(b.agent)
  if let aProvider, let bProvider, aProvider != bProvider {
    return false
  }
  let aTitle = normalizedLower(a.title)
  let bTitle = normalizedLower(b.title)
  if let aTitle, let bTitle, aTitle != bTitle {
    return false
  }
  return true
}

private nonisolated func mergeAgentPair(existing: HudAgent, incoming: HudAgent) -> HudAgent {
  let preferIncoming = (incoming.stateStartedAt ?? .distantPast) >= (existing.stateStartedAt ?? .distantPast)
  let primary = preferIncoming ? incoming : existing
  let secondary = preferIncoming ? existing : incoming
  return HudAgent(
    orcaSessionId: primary.orcaSessionId ?? secondary.orcaSessionId,
    paneKey: primary.paneKey ?? secondary.paneKey,
    title: primary.title ?? secondary.title,
    agent: primary.agent ?? secondary.agent,
    state: primary.state,
    workspace: primary.workspace ?? secondary.workspace,
    branch: primary.branch ?? secondary.branch,
    stageComment: primary.stageComment ?? secondary.stageComment,
    lastMessage: primary.lastMessage ?? secondary.lastMessage,
    stateStartedAt: primary.stateStartedAt ?? secondary.stateStartedAt,
    workingDirectory: primary.workingDirectory ?? secondary.workingDirectory,
    resumeSessionId: primary.resumeSessionId ?? secondary.resumeSessionId
  )
}

nonisolated func linkItemsAndQuestions(
  items: [HudItem],
  questions: [HudQuestion],
  automations: [HudAutomation]
) -> (items: [HudItem], questions: [HudQuestion]) {
  let autoById = Dictionary(uniqueKeysWithValues: automations.map { ($0.id, $0) })
  var nextItems = items.map { item -> HudItem in
    var copy = item
    let runTimes = copy.automationIds.compactMap { id -> Date? in
      guard let ms = autoById[id]?.nextRunAt else { return nil }
      return normalizeTimestamp(ms)
    }
    if let earliest = runTimes.min() {
      copy.scheduledFor = earliest
    }
    return copy
  }
  var nextQuestions = questions

  for qIndex in nextQuestions.indices {
    let q = nextQuestions[qIndex]
    var matchIndex: Int?
    if let taskId = q.taskId {
      matchIndex = nextItems.firstIndex(where: { $0.id == taskId })
    }
    if matchIndex == nil, let dispatchId = q.dispatchId {
      matchIndex = nextItems.firstIndex(where: { $0.dispatchIds.contains(dispatchId) })
    }
    if matchIndex == nil, let key = extractIssueKey(from: [q.subject, q.body]) {
      matchIndex = nextItems.firstIndex(where: { $0.issueKey == key })
    }
    guard let idx = matchIndex else { continue }
    nextQuestions[qIndex].itemId = nextItems[idx].linkKey
    if !nextItems[idx].questionIds.contains(q.id) {
      nextItems[idx].questionIds.append(q.id)
    }
  }
  return (nextItems, nextQuestions)
}

nonisolated func applyStallDetection(
  items: [HudItem],
  agents: [HudAgent],
  thresholdMinutes: Int,
  now: Date = Date()
) -> [HudItem] {
  let thresholdSeconds = Double(max(1, thresholdMinutes)) * 60.0
  return items.map { item in
    var copy = item
    guard copy.normalizedStatus == "in-progress" && !copy.needsInput else {
      copy.stalled = false
      copy.stallMinutes = 0
      copy.stallReason = nil
      return copy
    }

    let matching = agents.filter { itemMatchesAgent(item: copy, agent: $0) }
    if matching.contains(where: \.isWorking) {
      copy.stalled = false
      copy.stallMinutes = 0
      copy.stallReason = nil
      return copy
    }

    let latestAgentDate = matching.compactMap(\.stateStartedAt).max()
    let effectiveDate = [copy.updatedAt, latestAgentDate].compactMap { $0 }.max()
    guard let effectiveDate else {
      copy.stalled = false
      copy.stallMinutes = 0
      copy.stallReason = nil
      return copy
    }

    let elapsed = max(0, now.timeIntervalSince(effectiveDate))
    if elapsed < thresholdSeconds {
      copy.stalled = false
      copy.stallMinutes = 0
      copy.stallReason = nil
      return copy
    }

    let minutes = Int(elapsed / 60.0)
    copy.stalled = true
    copy.stallMinutes = minutes
    copy.stallReason = matching.isEmpty
      ? "No active agent seen for \(minutes)m"
      : "No working agent for \(minutes)m"
    return copy
  }
}

private nonisolated func itemMatchesAgent(item: HudItem, agent: HudAgent) -> Bool {
  guard let key = item.issueKey, !key.hasPrefix("#") else { return false }
  let haystack = [agent.title, agent.branch, agent.workspace].compactMap { $0 }.joined(separator: " ").lowercased()
  return haystack.contains(key.lowercased())
}

nonisolated func extractIssueKey(from texts: [String?]) -> String? {
  for raw in texts {
    guard let raw else { continue }
    if let match = firstRegexMatch(#"\b([A-Z][A-Z0-9]{1,9}-\d+)\b"#, in: raw, group: 1, caseInsensitive: true) {
      return match.uppercased()
    }
  }
  for raw in texts {
    guard let raw else { continue }
    if let number = firstRegexMatch(#"/(?:-/)?issues/(\d+)\b"#, in: raw, group: 1, caseInsensitive: true) {
      return "#\(number)"
    }
  }
  return nil
}

nonisolated func extractIssueUrl(from text: String) -> String? {
  let patterns = [
    #"https://linear\.app/[^/\s]+/issue/[A-Za-z][A-Za-z0-9]{1,9}-\d+(?:/[^\s)>\]"'`]*)?"#,
    #"https://[^\s/]+\.atlassian\.net/browse/[A-Za-z][A-Za-z0-9]{1,9}-\d+"#,
    #"https://github\.com/[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+/issues/\d+"#,
    #"https://gitlab\.com/[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+/-/issues/\d+"#
  ]
  for pattern in patterns {
    if let match = firstRegexMatch(pattern, in: text, group: 0, caseInsensitive: true) {
      return safeHttpURLString(match)
    }
  }
  return nil
}

nonisolated func extractPrUrls(from text: String) -> [String] {
  var urls: [String] = []
  let fullPattern = #"https?://(?:github\.com|gitlab\.com)/[^\s)>\]"'`]+(?:/pull/\d+|/-/merge_requests/\d+)"#
  for match in regexMatches(fullPattern, in: text, group: 0, caseInsensitive: true) {
    if let safe = safeHttpURLString(match), !urls.contains(safe) {
      urls.append(safe)
    }
  }
  if let range = text.range(of: #"^pr:([A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+)#(\d+)$"#, options: [.regularExpression, .caseInsensitive]) {
    let raw = String(text[range])
    if let repo = firstRegexMatch(#"^pr:([^#]+)#(\d+)$"#, in: raw, group: 1, caseInsensitive: true),
       let num = firstRegexMatch(#"^pr:([^#]+)#(\d+)$"#, in: raw, group: 2, caseInsensitive: true) {
      let url = "https://github.com/\(repo)/pull/\(num)"
      if !urls.contains(url) { urls.append(url) }
    }
  }
  return urls
}

nonisolated func resolveIssueUrl(explicit: String?, key: String?, template: String?) -> String? {
  if let safe = safeHttpURLString(explicit) { return safe }
  guard let key, !key.hasPrefix("#"),
        let rawTemplate = template?.trimmingCharacters(in: .whitespacesAndNewlines),
        let safeTemplate = safeHttpURLString(rawTemplate),
        safeTemplate.contains("{key}") else {
    return nil
  }
  let encoded = key.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? key
  return safeHttpURLString(safeTemplate.replacingOccurrences(of: "{key}", with: encoded))
}

nonisolated func safeHttpURLString(_ candidate: String?) -> String? {
  guard let trimmed = candidate?.trimmingCharacters(in: .whitespacesAndNewlines),
        !trimmed.isEmpty,
        let url = URL(string: trimmed),
        let scheme = url.scheme?.lowercased(),
        scheme == "http" || scheme == "https" else {
    return nil
  }
  return trimmed
}

nonisolated func summarizeText(_ text: String, limit: Int = 200) -> String {
  let clean = text.trimmingCharacters(in: .whitespacesAndNewlines)
  guard !clean.isEmpty else { return "" }
  let paragraphs = clean.components(separatedBy: "\n\n")
  let first = paragraphs.first?.trimmingCharacters(in: .whitespacesAndNewlines) ?? clean
  if first.count <= limit { return first }
  let shortened = String(first.prefix(max(1, limit - 1)))
  if let spaceIndex = shortened.lastIndex(of: " "), shortened.distance(from: shortened.startIndex, to: spaceIndex) > limit / 2 {
    return String(shortened[..<spaceIndex]).trimmingCharacters(in: .whitespaces) + "…"
  }
  return shortened.trimmingCharacters(in: .whitespaces) + "…"
}

nonisolated enum MarkdownBlock: Equatable, Sendable {
  case recommendation(String)
  case heading(String)
  case bullet(String)
  case paragraph(String)
}

nonisolated func parseMarkdownBlocks(_ text: String) -> [MarkdownBlock] {
  let normalized = text
    .replacingOccurrences(of: "\r\n", with: "\n")
    .replacingOccurrences(of: "\r", with: "\n")
  let lines = normalized.components(separatedBy: "\n")
  var blocks: [MarkdownBlock] = []
  var paragraphLines: [String] = []

  func flushParagraph() {
    let joined = paragraphLines.joined(separator: " ").trimmingCharacters(in: .whitespacesAndNewlines)
    if !joined.isEmpty {
      blocks.append(.paragraph(joined))
    }
    paragraphLines.removeAll(keepingCapacity: true)
  }

  for rawLine in lines {
    let trimmed = rawLine.trimmingCharacters(in: .whitespaces)
    if trimmed.isEmpty {
      flushParagraph()
      continue
    }

    let lower = trimmed.lowercased()
    if let prefixRange = matchRecommendationPrefix(in: lower, original: trimmed) {
      flushParagraph()
      let body = String(trimmed[prefixRange.upperBound...]).trimmingCharacters(in: .whitespaces)
      if !body.isEmpty {
        blocks.append(.recommendation(body))
      }
      continue
    }

    if let headingText = parseHeadingLine(trimmed) {
      flushParagraph()
      blocks.append(.heading(headingText))
      continue
    }

    if let bulletText = parseBulletLine(trimmed) {
      flushParagraph()
      blocks.append(.bullet(bulletText))
      continue
    }

    paragraphLines.append(trimmed)
  }

  flushParagraph()
  return blocks
}

private nonisolated func matchRecommendationPrefix(in lower: String, original: String) -> Range<String.Index>? {
  let prefixes = ["**recommendation:**", "**recommended:**", "recommendation:", "recommended:"]
  for prefix in prefixes where lower.hasPrefix(prefix) {
    let end = original.index(original.startIndex, offsetBy: prefix.count)
    return original.startIndex..<end
  }
  return nil
}

private nonisolated func parseHeadingLine(_ trimmed: String) -> String? {
  if let range = trimmed.range(of: #"^#{1,6}\s+"#, options: .regularExpression) {
    let text = String(trimmed[range.upperBound...]).trimmingCharacters(in: .whitespaces)
    return text.isEmpty ? nil : text
  }
  if trimmed.hasPrefix("**"), trimmed.hasSuffix("**"), trimmed.count > 4 {
    let inner = String(trimmed.dropFirst(2).dropLast(2)).trimmingCharacters(in: .whitespaces)
    if !inner.isEmpty && !inner.contains("**") {
      return inner
    }
  }
  return nil
}

private nonisolated func parseBulletLine(_ trimmed: String) -> String? {
  for prefix in ["- ", "* ", "• "] where trimmed.hasPrefix(prefix) {
    let text = String(trimmed.dropFirst(prefix.count)).trimmingCharacters(in: .whitespaces)
    return text.isEmpty ? nil : text
  }
  if let range = trimmed.range(of: #"^\d+\.\s+"#, options: .regularExpression) {
    let text = String(trimmed[range.upperBound...]).trimmingCharacters(in: .whitespaces)
    return text.isEmpty ? nil : text
  }
  return nil
}

nonisolated func composeDecisionReply(
  prompts: [HudItemPrompt],
  selections: [Int: String],
  freeform: String
) -> String {
  let note = freeform.trimmingCharacters(in: .whitespacesAndNewlines)
  var ordered: [(prompt: String, choice: String)] = []
  for idx in prompts.indices {
    if let choice = selections[idx]?.trimmingCharacters(in: .whitespacesAndNewlines), !choice.isEmpty {
      ordered.append((prompts[idx].prompt, choice))
    }
  }

  if ordered.isEmpty {
    return note
  }
  if prompts.count == 1 && ordered.count == 1 {
    if note.isEmpty {
      return ordered[0].choice
    }
    return "Selected: \(ordered[0].choice)\n\n\(note)"
  }
  let lines = ordered.map { "- \($0.prompt): \($0.choice)" }.joined(separator: "\n")
  if note.isEmpty {
    return lines
  }
  return "\(lines)\n\nNote: \(note)"
}

// MARK: - Private Parsing Utilities

private nonisolated func unwrapJSONEnvelope(_ raw: Any) -> Any {
  guard let dict = raw as? [String: Any] else { return raw }
  if let result = dict["result"], dict["ok"] != nil || dict["id"] != nil || dict["_meta"] != nil {
    return result
  }
  return raw
}

private nonisolated func splitOptionLabelAndDetail(_ raw: String, explicitDetail: String?) -> (String, String?) {
  if let explicitDetail {
    return (raw, explicitDetail)
  }
  guard let range = raw.range(of: " | ") else {
    return (raw, nil)
  }
  let head = String(raw[..<range.lowerBound]).trimmingCharacters(in: .whitespacesAndNewlines)
  let tail = String(raw[range.upperBound...]).trimmingCharacters(in: .whitespacesAndNewlines)
  if !head.isEmpty && !tail.isEmpty {
    return (head, tail)
  }
  return (raw, nil)
}

private nonisolated func nonEmptyString(_ value: Any?) -> String? {
  guard let text = value as? String else { return nil }
  let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
  return trimmed.isEmpty ? nil : trimmed
}

private nonisolated func normalizeTimestamp(_ num: Double) -> Date {
  let seconds = (num > 0 && num < 10_000_000_000) ? num : (num / 1000.0)
  return Date(timeIntervalSince1970: seconds)
}

private nonisolated func parseFlexibleTimestamp(_ value: Any?) -> Date? {
  if let num = value as? Double, num.isFinite {
    return normalizeTimestamp(num)
  }
  if let num = value as? Int {
    return normalizeTimestamp(Double(num))
  }
  if let str = value as? String {
    let trimmed = str.trimmingCharacters(in: .whitespacesAndNewlines)
    if let num = Double(trimmed), num.isFinite {
      return normalizeTimestamp(num)
    }
    let iso = ISO8601DateFormatter()
    iso.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
    if let date = iso.date(from: trimmed) { return date }
    iso.formatOptions = [.withInternetDateTime]
    return iso.date(from: trimmed)
  }
  return nil
}

private nonisolated func decodeFlexibleDate<K: CodingKey>(from container: KeyedDecodingContainer<K>, keys: [K]) -> Date? {
  for key in keys {
    if let doubleValue = try? container.decodeIfPresent(Double.self, forKey: key) {
      return normalizeTimestamp(doubleValue)
    }
    if let intValue = try? container.decodeIfPresent(Int.self, forKey: key) {
      return normalizeTimestamp(Double(intValue))
    }
    if let stringValue = try? container.decodeIfPresent(String.self, forKey: key),
       let parsed = parseFlexibleTimestamp(stringValue) {
      return parsed
    }
  }
  return nil
}

private nonisolated func splitTableColumns(_ line: String) -> [String] {
  guard let regex = try? NSRegularExpression(pattern: #"\t+|\s{2,}"#) else {
    return [line]
  }
  let nsLine = line as NSString
  let matches = regex.matches(in: line, range: NSRange(location: 0, length: nsLine.length))
  var cols: [String] = []
  var cursor = 0
  for match in matches {
    let part = nsLine.substring(with: NSRange(location: cursor, length: match.range.location - cursor))
      .trimmingCharacters(in: .whitespaces)
    if !part.isEmpty { cols.append(part) }
    cursor = match.range.location + match.range.length
  }
  let tail = nsLine.substring(from: cursor).trimmingCharacters(in: .whitespaces)
  if !tail.isEmpty { cols.append(tail) }
  return cols
}

private nonisolated func firstRegexMatch(_ pattern: String, in text: String, group: Int, caseInsensitive: Bool = false) -> String? {
  regexMatches(pattern, in: text, group: group, caseInsensitive: caseInsensitive).first
}

private nonisolated func regexMatches(_ pattern: String, in text: String, group: Int, caseInsensitive: Bool = false) -> [String] {
  let options: NSRegularExpression.Options = caseInsensitive ? [.caseInsensitive] : []
  guard let regex = try? NSRegularExpression(pattern: pattern, options: options) else { return [] }
  let nsText = text as NSString
  return regex.matches(in: text, range: NSRange(location: 0, length: nsText.length)).compactMap { match in
    guard match.numberOfRanges > group else { return nil }
    let range = match.range(at: group)
    guard range.location != NSNotFound else { return nil }
    return nsText.substring(with: range)
  }
}
