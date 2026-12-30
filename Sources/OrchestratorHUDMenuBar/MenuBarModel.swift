import AppKit
import Combine
import Foundation
import ServiceManagement

final class MenuBarModel: ObservableObject {
  private let dataSource: CLIClient
  private let claudeClient: ClaudeClient
  private let defaults: UserDefaults
  private var pollingTask: Task<Void, Never>?
  private var slotsTask: Task<Void, Never>?
  private var feedbackTask: Task<Void, Never>?
  private let decisionWindow = DecisionWindowController()

  private enum Keys {
    static let claudeEnabled = "hud.claudeEnabled"
    static let sourceMode = "hud.sourceMode"
    static let includeWorkerQuestions = "hud.includeWorkerQuestions"
    static let autoRefresh = "hud.autoRefreshEnabled"
    static let refreshInterval = "hud.refreshIntervalSeconds"
    static let appearance = "hud.appearance"
  }

  let isDemoMode: Bool
  let resolvedOrcaPath: String
  let resolvedSettingsPath: String
  let resolvedClaudePath: String
  let resolvedClaudeDir: String

  @Published private(set) var snapshot: HudSnapshot = .empty
  @Published var claudeEnabled: Bool {
    didSet {
      guard claudeEnabled != oldValue else { return }
      defaults.set(claudeEnabled, forKey: Keys.claudeEnabled)
      if !claudeEnabled && sourceMode != .orca {
        sourceMode = .orca
      }
    }
  }
  @Published var sourceMode: HudDataSourceMode {
    didSet {
      guard sourceMode != oldValue else { return }
      defaults.set(sourceMode.rawValue, forKey: Keys.sourceMode)
      errorMessage = nil
      if isDemoMode {
        applyDemoSnapshot()
      } else {
        Task { await refresh() }
      }
    }
  }

  var effectiveSourceMode: HudDataSourceMode {
    claudeEnabled ? sourceMode : .orca
  }
  @Published var selectedTab: HudTab = .tasks
  @Published var showingSettings = false
  @Published var taskFilter: TaskFilterChip = .all
  @Published var agentFilter: AgentFilterChip = .all
  @Published var selectedSlotId: String?
  @Published var answerDrafts: [String: String] = [:]
  @Published private(set) var answeringQuestionId: String?
  @Published private(set) var isRefreshing = false
  @Published private(set) var isLoadingSlots = false
  @Published private(set) var errorMessage: String?
  @Published private(set) var actionFeedback: String?
  @Published private(set) var lastUpdated: Date?
  @Published private(set) var settingsSummary: HudSettings = .defaults
  @Published var autoRefreshEnabled: Bool {
    didSet {
      defaults.set(autoRefreshEnabled, forKey: Keys.autoRefresh)
      if !isDemoMode { restartPolling() }
    }
  }
  @Published var refreshIntervalSeconds: Int {
    didSet {
      defaults.set(refreshIntervalSeconds, forKey: Keys.refreshInterval)
      if !isDemoMode { restartPolling() }
    }
  }
  @Published var appearance: HudAppearance {
    didSet {
      defaults.set(appearance.rawValue, forKey: Keys.appearance)
    }
  }
  @Published var includeWorkerQuestions: Bool {
    didSet {
      guard includeWorkerQuestions != oldValue else { return }
      defaults.set(includeWorkerQuestions, forKey: Keys.includeWorkerQuestions)
      if !isDemoMode {
        Task { await refresh() }
      }
    }
  }
  @Published private(set) var launchAtLogin = false
  @Published private(set) var launchAtLoginError: String?

  init(
    dataSource: CLIClient = .live,
    claudeClient: ClaudeClient = .live,
    demoMode: Bool = false,
    initialSourceMode: HudDataSourceMode? = nil,
    defaults: UserDefaults = .standard
  ) {
    self.dataSource = dataSource
    self.claudeClient = claudeClient
    self.isDemoMode = demoMode
    self.defaults = defaults
    self.resolvedOrcaPath = dataSource.orcaExecutable
    self.resolvedSettingsPath = dataSource.settingsURL.path
    self.resolvedClaudePath = claudeClient.claudeExecutable
    self.resolvedClaudeDir = claudeClient.claudeDir.path

    let loadedSettings = demoMode ? .defaults : dataSource.loadSettingsSafe()
    self.settingsSummary = loadedSettings

    if let initialSourceMode {
      self.claudeEnabled = initialSourceMode != .orca ? true : (defaults.object(forKey: Keys.claudeEnabled) == nil ? true : defaults.bool(forKey: Keys.claudeEnabled))
      self.sourceMode = initialSourceMode
    } else {
      let enabled = defaults.object(forKey: Keys.claudeEnabled) == nil ? true : defaults.bool(forKey: Keys.claudeEnabled)
      self.claudeEnabled = enabled
      if enabled,
         let rawMode = defaults.string(forKey: Keys.sourceMode),
         let parsed = HudDataSourceMode(rawValue: rawMode) {
        self.sourceMode = parsed
      } else {
        self.sourceMode = .orca
      }
    }

    if defaults.object(forKey: Keys.autoRefresh) != nil {
      self.autoRefreshEnabled = defaults.bool(forKey: Keys.autoRefresh)
    } else {
      self.autoRefreshEnabled = true
    }

    let savedInterval = defaults.integer(forKey: Keys.refreshInterval)
    if [10, 20, 30, 60].contains(savedInterval) {
      self.refreshIntervalSeconds = savedInterval
    } else if let settingsInterval = loadedSettings.pollIntervalSeconds, [10, 20, 30, 60].contains(settingsInterval) {
      self.refreshIntervalSeconds = settingsInterval
    } else {
      self.refreshIntervalSeconds = 20
    }

    if let rawAppearance = defaults.string(forKey: Keys.appearance),
       let parsed = HudAppearance(rawValue: rawAppearance) {
      self.appearance = parsed
    } else {
      self.appearance = .dark
    }

    if defaults.object(forKey: Keys.includeWorkerQuestions) != nil {
      self.includeWorkerQuestions = defaults.bool(forKey: Keys.includeWorkerQuestions)
    } else {
      self.includeWorkerQuestions = loadedSettings.includeWorkerQuestions ?? false
    }

    self.launchAtLogin = SMAppService.mainApp.status == .enabled

    if demoMode {
      self.settingsSummary = HudSettings(
        botFilter: nil,
        pollIntervalSeconds: 20,
        stallThresholdMinutes: 25,
        includeWorkerQuestions: false,
        slotCommand: "make status JSON=1",
        slotWorkingDir: "~/projects/dev-stacks",
        maxSlots: 9,
        issueUrlTemplate: "https://linear.app/acme/issue/{key}"
      )
      applyDemoSnapshot()
    }
  }

  private func applyDemoSnapshot() {
    switch effectiveSourceMode {
    case .orca:
      let demo = HudSnapshot.demo
      snapshot = demo
      selectedSlotId = demo.slots.first?.id
    case .claude:
      snapshot = HudSnapshot.claudeDemo
      selectedSlotId = nil
    case .both:
      let orca = HudSnapshot.demo
      let claude = HudSnapshot.claudeDemo
      snapshot = HudSnapshot(
        items: (claude.items + orca.items).sorted { $0.sortRank < $1.sortRank },
        questions: orca.questions,
        agents: mergeAgents(orca: orca.agents, claude: claude.agents),
        automations: orca.automations,
        slots: orca.slots,
        maxSlots: orca.maxSlots,
        slotsConfigured: true
      )
      selectedSlotId = orca.slots.first?.id
    }
    lastUpdated = Date()
  }

  var badgeText: String {
    if snapshot.stalled > 0 { return "\(snapshot.stalled + snapshot.needsYou)!" }
    if snapshot.needsYou > 0 { return "\(snapshot.needsYou)!" }
    if snapshot.inProgress > 0 { return String(snapshot.inProgress) }
    if snapshot.working > 0 { return String(snapshot.working) }
    return "—"
  }

  var alertTone: HudAlertTone {
    if snapshot.stalled > 0 || errorMessage != nil { return .problem }
    if snapshot.needsYou > 0 { return .attention }
    return .normal
  }

  var needsAttention: Bool {
    alertTone != .normal
  }

  var headerStatusText: String {
    if snapshot.stalled > 0 { return "\(snapshot.stalled) stalled" }
    if snapshot.needsYou > 0 { return "\(snapshot.needsYou) needs input" }
    let taskCount = snapshot.inProgress
    let agentCount = snapshot.working
    if taskCount > 0 && agentCount > 0 {
      return "\(taskCount) \(taskCount == 1 ? "task" : "tasks") · \(agentCount) \(agentCount == 1 ? "agent" : "agents")"
    }
    if taskCount > 0 { return "\(taskCount) \(taskCount == 1 ? "task" : "tasks")" }
    if agentCount > 0 { return "\(agentCount) \(agentCount == 1 ? "agent" : "agents")" }
    let waitingCount = snapshot.waiting + snapshot.scheduled
    if waitingCount > 0 { return "\(waitingCount) waiting" }
    if snapshot.queued > 0 { return "\(snapshot.queued) queued" }
    return "Idle"
  }

  func start() {
    guard !isDemoMode else { return }
    guard pollingTask == nil else { return }
    restartPolling(immediate: true)
  }

  func stop() {
    pollingTask?.cancel()
    pollingTask = nil
    slotsTask?.cancel()
    slotsTask = nil
    feedbackTask?.cancel()
    feedbackTask = nil
  }

  private func showFeedback(_ message: String) {
    actionFeedback = message
    feedbackTask?.cancel()
    feedbackTask = Task { [weak self] in
      try? await Task.sleep(for: .seconds(2.5))
      if !Task.isCancelled {
        self?.actionFeedback = nil
      }
    }
  }

  private func restartPolling(immediate: Bool = false) {
    pollingTask?.cancel()
    pollingTask = nil
    guard !isDemoMode, autoRefreshEnabled else {
      if immediate {
        Task { await refresh() }
      }
      return
    }
    let interval = max(10, refreshIntervalSeconds)
    pollingTask = Task { [weak self] in
      guard let self else { return }
      if immediate {
        await self.refresh()
      }
      while !Task.isCancelled {
        do {
          try await Task.sleep(for: .seconds(interval))
        } catch {
          return
        }
        await self.refresh()
      }
    }
  }

  func refresh() async {
    if isDemoMode {
      applyDemoSnapshot()
      showFeedback("Demo snapshot refreshed")
      return
    }
    guard !isRefreshing else { return }
    isRefreshing = true
    defer { isRefreshing = false }

    let activeMode = effectiveSourceMode
    let settings = dataSource.loadSettingsSafe()
    settingsSummary = settings

    // Start slow slot command independently when Orca slots are active.
    if activeMode != .claude && slotsTask == nil {
      let hasSlotCmd = !(settings.slotCommand?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ?? true)
      if hasSlotCmd {
        isLoadingSlots = true
        slotsTask = Task { [weak self] in
          guard let self else { return }
          let result = await self.dataSource.loadSlots(settings: settings)
          var updated = self.snapshot
          updated.slots = result.slots
          updated.slotsConfigured = result.configured
          updated.slotsError = result.error
          updated.maxSlots = settings.maxSlots ?? result.slots.count
          self.snapshot = updated
          if self.selectedSlotId == nil || !result.slots.contains(where: { $0.id == self.selectedSlotId }) {
            self.selectedSlotId = result.slots.first?.id
          }
          self.isLoadingSlots = false
          self.slotsTask = nil
        }
      } else {
        isLoadingSlots = false
      }
    }

    switch activeMode {
    case .orca:
      do {
        let core = try await dataSource.loadCoreData(settings: settings, includeWorkerQuestions: includeWorkerQuestions)
        let currentSlots = snapshot.slots
        let currentSlotsConfigured = snapshot.slotsConfigured || !(settings.slotCommand?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ?? true)
        snapshot = HudSnapshot(
          items: core.items,
          questions: core.questions,
          agents: core.agents,
          automations: core.automations,
          slots: currentSlots,
          maxSlots: settings.maxSlots ?? currentSlots.count,
          slotsConfigured: currentSlotsConfigured,
          slotsError: snapshot.slotsError
        )
        lastUpdated = Date()
        errorMessage = nil
      } catch {
        errorMessage = error.localizedDescription
      }

    case .claude:
      let claudeCore = await claudeClient.loadCoreData(settings: settings)
      let hasSlotCmd = !(settings.slotCommand?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ?? true)
      snapshot = HudSnapshot(
        items: claudeCore.items,
        questions: [],
        agents: claudeCore.agents,
        automations: claudeCore.automations,
        slots: hasSlotCmd ? snapshot.slots : [],
        maxSlots: hasSlotCmd ? (settings.maxSlots ?? snapshot.slots.count) : 0,
        slotsConfigured: hasSlotCmd && !snapshot.slots.isEmpty,
        slotsError: nil
      )
      lastUpdated = Date()
      errorMessage = nil

    case .both:
      async let claudeTask = claudeClient.loadCoreData(settings: settings)
      var orcaCore: CoreHudPayload?
      var orcaError: Error?
      do {
        orcaCore = try await dataSource.loadCoreData(settings: settings, includeWorkerQuestions: includeWorkerQuestions)
      } catch {
        orcaError = error
      }
      let claudeCore = await claudeTask

      let mergedItems = ((orcaCore?.items ?? []) + claudeCore.items).sorted { lhs, rhs in
        if lhs.sortRank != rhs.sortRank { return lhs.sortRank < rhs.sortRank }
        return (rhs.updatedAt ?? .distantPast) < (lhs.updatedAt ?? .distantPast)
      }
      let mergedAgents = mergeAgents(orca: orcaCore?.agents ?? [], claude: claudeCore.agents)
      let mergedAutomations = (orcaCore?.automations ?? []) + claudeCore.automations
      let currentSlots = snapshot.slots
      let currentSlotsConfigured = snapshot.slotsConfigured || !(settings.slotCommand?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ?? true)

      snapshot = HudSnapshot(
        items: mergedItems,
        questions: orcaCore?.questions ?? [],
        agents: mergedAgents,
        automations: mergedAutomations,
        slots: currentSlots,
        maxSlots: settings.maxSlots ?? currentSlots.count,
        slotsConfigured: currentSlotsConfigured,
        slotsError: snapshot.slotsError
      )
      lastUpdated = Date()
      if let orcaError {
        errorMessage = nil
        showFeedback("Orca offline · showing Claude (\(orcaError.localizedDescription.prefix(40)))")
      } else {
        errorMessage = nil
      }
    }
  }

  private func mergeAgents(orca: [HudAgent], claude: [HudAgent]) -> [HudAgent] {
    var result = orca
    for cAgent in claude {
      let alreadyPresent = result.contains { existing in
        if let sid = cAgent.resumeSessionId,
           sid == existing.resumeSessionId || sid == existing.orcaSessionId {
          return true
        }
        if let cwd = cAgent.workingDirectory, !cwd.isEmpty,
           (existing.agent ?? "").lowercased() == "claude" {
          if cwd == existing.workingDirectory {
            return true
          }
          let folder = URL(fileURLWithPath: cwd).lastPathComponent.lowercased()
          if existing.workspace?.lowercased() == folder,
             cAgent.branch == nil || existing.branch == nil || cAgent.branch == existing.branch {
            return true
          }
        }
        return false
      }
      if !alreadyPresent {
        result.append(cAgent)
      }
    }
    return result.sorted { lhs, rhs in
      if lhs.sortRank != rhs.sortRank { return lhs.sortRank < rhs.sortRank }
      return (rhs.stateStartedAt ?? .distantPast) < (lhs.stateStartedAt ?? .distantPast)
    }
  }

  func retrySlots() {
    guard !isDemoMode, slotsTask == nil else { return }
    let settings = dataSource.loadSettingsSafe()
    settingsSummary = settings
    isLoadingSlots = true
    slotsTask = Task { [weak self] in
      guard let self else { return }
      let result = await self.dataSource.loadSlots(settings: settings)
      var updated = self.snapshot
      updated.slots = result.slots
      updated.slotsConfigured = result.configured
      updated.slotsError = result.error
      updated.maxSlots = settings.maxSlots ?? result.slots.count
      self.snapshot = updated
      if self.selectedSlotId == nil || !result.slots.contains(where: { $0.id == self.selectedSlotId }) {
        self.selectedSlotId = result.slots.first?.id
      }
      self.isLoadingSlots = false
      self.slotsTask = nil
    }
  }

  func setSourceMode(_ mode: HudDataSourceMode) {
    sourceMode = mode
  }

  func selectTab(_ tab: HudTab) {
    showingSettings = false
    selectedTab = tab
  }

  func toggleSettings() {
    showingSettings.toggle()
  }

  func reviewAttention() {
    showingSettings = false
    selectedTab = .tasks
    taskFilter = .attention
  }

  func toggleTaskFilter(_ chip: TaskFilterChip) {
    if chip == .all || taskFilter == chip {
      taskFilter = .all
    } else {
      taskFilter = chip
    }
  }

  func toggleAgentFilter(_ chip: AgentFilterChip) {
    if chip == .all || agentFilter == chip {
      agentFilter = .all
    } else {
      agentFilter = chip
    }
  }

  func setLaunchAtLogin(_ enabled: Bool) {
    launchAtLoginError = nil
    if isDemoMode {
      launchAtLogin = enabled
      return
    }
    do {
      if enabled {
        try SMAppService.mainApp.register()
      } else {
        try SMAppService.mainApp.unregister()
      }
      launchAtLogin = SMAppService.mainApp.status == .enabled
    } catch {
      launchAtLogin = SMAppService.mainApp.status == .enabled
      launchAtLoginError = "Move the app to /Applications to change login launch."
    }
  }

  func openPrimaryTarget() {
    if effectiveSourceMode == .claude {
      openFolder(resolvedClaudeDir)
    } else {
      openInOrca()
    }
  }

  func openInOrca() {
    if isDemoMode {
      showFeedback("Demo: opens Orchestrator HUD in Orca")
      return
    }
    Task {
      do {
        try await dataSource.openInOrca()
      } catch {
        errorMessage = error.localizedDescription
      }
    }
  }

  func openChat(bot: String, chatId: String) {
    if isDemoMode {
      showFeedback("Demo: opens chat for \(bot)")
      return
    }
    Task {
      do {
        try await dataSource.openChat(bot: bot, chatId: chatId)
      } catch {
        errorMessage = error.localizedDescription
      }
    }
  }

  func fetchItemQuestion(for item: HudItem) async -> HudItemQuestion? {
    if isDemoMode || (item.chatId == nil && item.resumeSessionId != nil) {
      return item.itemQuestion
    }
    guard let fetched = await dataSource.loadItemQuestion(for: item) else {
      return nil
    }
    if let idx = snapshot.items.firstIndex(where: { $0.id == item.id && $0.bot == item.bot }) {
      var updated = snapshot
      updated.items[idx].itemQuestion = fetched
      snapshot = updated
    }
    return fetched
  }

  func openDecisionPopup(for item: HudItem, initialSelections: [Int: String] = [:]) {
    decisionWindow.show(item: item, model: self, initialSelections: initialSelections)
  }

  func submitDecision(for item: HudItem, body: String) async throws {
    let trimmed = body.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !trimmed.isEmpty else { return }
    if isDemoMode {
      showFeedback("Demo: sent decision to \(item.bot)")
      return
    }
    if item.chatId == nil && item.resumeSessionId != nil {
      NSPasteboard.general.clearContents()
      NSPasteboard.general.setString(trimmed, forType: .string)
      showFeedback("Copied answer — paste in Claude")
      return
    }
    if let firstQId = item.questionIds.first,
       let question = snapshot.questions.first(where: { $0.id == firstQId }) {
      try await dataSource.answerQuestion(id: question.id, body: trimmed, runId: question.runId)
      await refresh()
      showFeedback("Answer sent")
      return
    }
    try await dataSource.answerBotItem(item: item, body: trimmed)
    await refresh()
    showFeedback("Decision sent to \(item.bot)")
  }

  func copyTextAndOpenChat(_ text: String, item: HudItem) {
    NSPasteboard.general.clearContents()
    NSPasteboard.general.setString(text, forType: .string)
    if let chatId = item.chatId {
      openChat(bot: item.bot, chatId: chatId)
      showFeedback("Copied answer · opening chat")
    } else {
      showFeedback("Copied answer")
    }
  }

  func openFolder(_ path: String) {
    guard !path.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
    if isDemoMode {
      showFeedback("Demo: opens \(URL(fileURLWithPath: path).lastPathComponent)")
      return
    }
    NSWorkspace.shared.open(URL(fileURLWithPath: path))
  }

  func copyResumeCommand(sessionId: String) {
    let command = "claude --resume \(sessionId)"
    NSPasteboard.general.clearContents()
    NSPasteboard.general.setString(command, forType: .string)
    showFeedback("Copied resume command")
  }

  func copyChoiceText(_ choice: String) {
    NSPasteboard.general.clearContents()
    NSPasteboard.general.setString(choice, forType: .string)
    showFeedback("Copied choice — paste in Claude")
  }

  func copyClaudeHookSnippet() {
    NSPasteboard.general.clearContents()
    NSPasteboard.general.setString(ClaudeClient.hookSnippet, forType: .string)
    showFeedback("Copied Claude hook snippet")
  }

  func openExternalURL(_ urlString: String) {
    guard let safe = safeHttpURLString(urlString), let url = URL(string: safe) else { return }
    if isDemoMode {
      showFeedback("Demo: opens \(url.host ?? "link")")
      return
    }
    NSWorkspace.shared.open(url)
  }

  func answerQuestion(_ question: HudQuestion, body: String) {
    let trimmed = body.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !trimmed.isEmpty, answeringQuestionId == nil else { return }
    if isDemoMode {
      showFeedback("Demo: sent answer")
      answerDrafts[question.id] = ""
      return
    }
    answeringQuestionId = question.id
    errorMessage = nil
    Task {
      defer { answeringQuestionId = nil }
      do {
        try await dataSource.answerQuestion(id: question.id, body: trimmed, runId: question.runId)
        answerDrafts[question.id] = ""
        await refresh()
      } catch {
        errorMessage = error.localizedDescription
      }
    }
  }
}
