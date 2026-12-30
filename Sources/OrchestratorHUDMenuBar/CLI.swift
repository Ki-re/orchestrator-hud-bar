import Foundation

private nonisolated enum CLIError: LocalizedError, Sendable {
  case commandFailed(String)

  var errorDescription: String? {
    if case .commandFailed(let message) = self { return message }
    return "Command failed"
  }
}

nonisolated struct CoreHudPayload: Sendable {
  let settings: HudSettings
  let items: [HudItem]
  let questions: [HudQuestion]
  let agents: [HudAgent]
  let automations: [HudAutomation]
}

nonisolated struct SlotLoadResult: Sendable {
  let slots: [HudSlot]
  let configured: Bool
  let error: String?
}

nonisolated struct CLIClient: Sendable {
  let orcaExecutable: String
  let settingsURL: URL

  static let live = CLIClient(
    orcaExecutable: ProcessInfo.processInfo.environment["ORCA_CLI_COMMAND"]
      ?? "/Applications/Orca.app/Contents/Resources/bin/orca",
    settingsURL: ProcessInfo.processInfo.environment["ORCHESTRATOR_HUD_SETTINGS"].map {
      URL(fileURLWithPath: NSString(string: $0).expandingTildeInPath)
    } ?? FileManager.default.homeDirectoryForCurrentUser.appending(
      path: "Library/Application Support/orca/plugins-data/ki-re.orchestrator-hud/settings.json"
    )
  )

  func loadSettingsSafe() -> HudSettings {
    (try? JSONDecoder().decode(HudSettings.self, from: Data(contentsOf: settingsURL))) ?? .defaults
  }

  func loadCoreData(settings: HudSettings, includeWorkerQuestions: Bool = false) async throws -> CoreHudPayload {
    async let itemsTask = loadItems(botFilter: settings.botFilter, issueUrlTemplate: settings.issueUrlTemplate)
    async let agentsTask = loadAgents()
    async let automationsTask = loadAutomations()
    async let questionsTask: [HudQuestion] = includeWorkerQuestions ? loadPendingQuestions() : []

    let (rawItems, rawAgents, automations, rawQuestions) = try await (itemsTask, agentsTask, automationsTask, questionsTask)
    let agents = deduplicateAgents(rawAgents)
    let linked = linkItemsAndQuestions(items: rawItems, questions: rawQuestions, automations: automations)
    let threshold = settings.stallThresholdMinutes ?? 25
    let stalledItems = applyStallDetection(items: linked.items, agents: agents, thresholdMinutes: threshold)
      .sorted { lhs, rhs in
        if lhs.sortRank != rhs.sortRank { return lhs.sortRank < rhs.sortRank }
        return (rhs.updatedAt ?? .distantPast) < (lhs.updatedAt ?? .distantPast)
      }
    let sortedAgents = agents.sorted { lhs, rhs in
      if lhs.sortRank != rhs.sortRank { return lhs.sortRank < rhs.sortRank }
      return (rhs.stateStartedAt ?? .distantPast) < (lhs.stateStartedAt ?? .distantPast)
    }

    return CoreHudPayload(
      settings: settings,
      items: stalledItems,
      questions: linked.questions.sorted { ($0.createdAt ?? .distantPast) > ($1.createdAt ?? .distantPast) },
      agents: sortedAgents,
      automations: automations
    )
  }

  func loadSlots(settings: HudSettings) async -> SlotLoadResult {
    guard let command = settings.slotCommand?.trimmingCharacters(in: .whitespacesAndNewlines), !command.isEmpty else {
      return SlotLoadResult(slots: [], configured: false, error: nil)
    }
    let parts = splitCommand(command)
    guard let executable = parts.first else {
      return SlotLoadResult(slots: [], configured: true, error: "Slot command is empty.")
    }
    do {
      let cwd = settings.slotWorkingDir.map { URL(fileURLWithPath: NSString(string: $0).expandingTildeInPath) }
      let data = try await runProcess(executable: executable, args: Array(parts.dropFirst()), cwd: cwd)
      let rows = try parseSlotOutput(data, issueUrlTemplate: settings.issueUrlTemplate)
      return SlotLoadResult(slots: rows, configured: true, error: nil)
    } catch {
      return SlotLoadResult(slots: [], configured: true, error: error.localizedDescription)
    }
  }

  func openInOrca() async throws {
    _ = try await runOrca(["plugin", "open", "ki-re.orchestrator-hud", "--panel", "hud"])
  }

  func openChat(bot: String, chatId: String) async throws {
    _ = try await runOrca(["bot", "chats", "open", chatId, "--bot", bot, "--focus", "--json"])
  }

  func answerQuestion(id: String, body: String, runId: String?) async throws {
    var args = ["orchestration", "reply", "--id", id, "--body", body]
    if let runId, !runId.isEmpty {
      args.append(contentsOf: ["--run", runId])
    }
    args.append(contentsOf: ["--from", "plugin:orchestrator-hud", "--json"])
    let data = try await runOrca(args)
    if let dict = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any],
       (dict["ok"] as? Bool) == false {
      let error = dict["error"] as? [String: Any]
      throw CLIError.commandFailed((error?["message"] as? String) ?? "Orca rejected the answer.")
    }
  }

  func answerBotItem(item: HudItem, body: String) async throws {
    var args = [
      "orchestration", "send",
      "--to", "bot:\(item.bot)",
      "--type", "handoff",
      "--from", "plugin:orchestrator-hud",
      "--subject", "Owner decision: \(String(item.title.prefix(80)))",
      "--body", body
    ]
    if let number = item.number {
      args.append(contentsOf: ["--item", String(number)])
    } else if !item.id.isEmpty, Int(item.id) != nil {
      args.append(contentsOf: ["--item", item.id])
    } else if let chatId = item.chatId, !chatId.isEmpty {
      args.append(contentsOf: ["--chat", chatId])
    }
    args.append("--json")
    let data = try await runOrca(args)
    if let dict = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any],
       (dict["ok"] as? Bool) == false {
      let error = dict["error"] as? [String: Any]
      throw CLIError.commandFailed((error?["message"] as? String) ?? "Orca rejected the decision reply.")
    }
  }

  private func loadItems(botFilter: String?, issueUrlTemplate: String?) async throws -> [HudItem] {
    let botNames: [String]
    if let botFilter, !botFilter.trimmingCharacters(in: .whitespaces).isEmpty {
      botNames = [botFilter.trimmingCharacters(in: .whitespaces)]
    } else {
      nonisolated struct BotListResult: Decodable { let bots: [BotRecord] }
      nonisolated struct BotRecord: Decodable { let name: String }
      let data = try await runOrca(["bot", "list", "--json"])
      botNames = try decodeOrcaResult(BotListResult.self, from: data).bots.map(\.name)
    }

    var allItems: [HudItem] = []
    for name in botNames {
      let data = try await runOrca(["bot", "item", "list", "--bot", name, "--limit", "100", "--json"])
      var parsed = try decodeOrcaResult(ItemsResult.self, from: data).items
      for index in parsed.indices {
        parsed[index].bot = name
        parsed[index].issueUrl = resolveIssueUrl(
          explicit: parsed[index].issueUrl,
          key: parsed[index].issueKey,
          template: issueUrlTemplate
        )
      }

      // Enrich structured question context for needs-you items in parallel.
      let itemsNeedingDetail = parsed.enumerated().filter { $0.element.normalizedStatus == "needs-you" }
      if !itemsNeedingDetail.isEmpty {
        let details = await withTaskGroup(of: (Int, HudItemQuestion?).self) { group in
          for (index, item) in itemsNeedingDetail {
            group.addTask {
              let fetched = await loadItemQuestion(for: item)
              return (index, fetched)
            }
          }
          var collected: [(Int, HudItemQuestion?)] = []
          for await pair in group { collected.append(pair) }
          return collected
        }
        for (index, question) in details {
          if let question {
            parsed[index].itemQuestion = question
          }
        }
      }

      allItems.append(contentsOf: parsed)
    }
    return allItems
  }

  func loadItemQuestion(for item: HudItem) async -> HudItemQuestion? {
    let primaryId = item.showIdentifier
    if let raw = try? await runOrca(["bot", "item", "show", primaryId, "--json"]),
       let parsed = parseBotItemQuestion(from: raw) {
      if !parsed.prompts.isEmpty || item.uid == nil || item.uid == primaryId {
        return parsed
      }
    }
    if let uid = item.uid, uid != primaryId,
       let raw = try? await runOrca(["bot", "item", "show", uid, "--json"]) {
      return parseBotItemQuestion(from: raw)
    }
    return nil
  }

  private func loadAgents() async throws -> [HudAgent] {
    let data = try await runOrca(["agent", "list", "--json"])
    return try decodeOrcaResult(AgentsResult.self, from: data).agents
  }

  private func loadAutomations() async throws -> [HudAutomation] {
    let data = try await runOrca(["automations", "list", "--json"])
    return try decodeOrcaResult(AutomationsResult.self, from: data).automations
  }

  private func loadPendingQuestions() async -> [HudQuestion] {
    guard let data = try? await runOrca(["orchestration", "inbox", "--pending-questions", "--full", "--json"]) else {
      return []
    }
    return parsePendingQuestions(from: data)
  }

  private func runOrca(_ args: [String]) async throws -> Data {
    try await runProcess(executable: orcaExecutable, args: args)
  }

  @concurrent
  private func runProcess(executable: String, args: [String], cwd: URL? = nil) async throws -> Data {
    try runProcessSync(executable: executable, args: args, cwd: cwd)
  }
}

nonisolated func runProcessSync(executable: String, args: [String], cwd: URL? = nil) throws -> Data {
  let process = Process()
  let stdout = Pipe()
  let stderr = Pipe()
  process.executableURL = URL(fileURLWithPath: "/usr/bin/env")
  process.arguments = [executable] + args
  process.currentDirectoryURL = cwd
  process.standardOutput = stdout
  process.standardError = stderr
  try process.run()

  // Drain stdout and stderr concurrently to avoid pipe deadlocks on large JSON outputs.
  final class DataBox: @unchecked Sendable {
    var data = Data()
  }
  let outBox = DataBox()
  let errBox = DataBox()
  let group = DispatchGroup()

  group.enter()
  DispatchQueue.global(qos: .userInitiated).async {
    outBox.data = stdout.fileHandleForReading.readDataToEndOfFile()
    group.leave()
  }

  group.enter()
  DispatchQueue.global(qos: .userInitiated).async {
    errBox.data = stderr.fileHandleForReading.readDataToEndOfFile()
    group.leave()
  }

  process.waitUntilExit()
  group.wait()

  guard process.terminationStatus == 0 else {
    let message = String(decoding: errBox.data, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
    throw CLIError.commandFailed(
      message.isEmpty
        ? "\(executable) exited with status \(process.terminationStatus)"
        : String(message.prefix(240))
    )
  }
  return outBox.data
}

private nonisolated func splitCommand(_ command: String) -> [String] {
  var result: [String] = []
  var current = ""
  var quote: Character?
  var escaped = false
  for character in command {
    if escaped {
      current.append(character)
      escaped = false
      continue
    }
    if character == "\\" && quote != "'" {
      escaped = true
      continue
    }
    if character == "\"" || character == "'" {
      if quote == character {
        quote = nil
      } else if quote == nil {
        quote = character
      } else {
        current.append(character)
      }
      continue
    }
    if character.isWhitespace && quote == nil {
      if !current.isEmpty {
        result.append(current)
        current = ""
      }
      continue
    }
    current.append(character)
  }
  if !current.isEmpty { result.append(current) }
  return result
}
