import Darwin
import Foundation

nonisolated struct ClaudeSessionRecord: Equatable, Sendable {
  let pid: Int
  let sessionId: String
  let cwd: String
  let startedAt: Date?
  let kind: String?
  let entrypoint: String?
  let name: String?
}

nonisolated struct ClaudeTranscriptHint: Equatable, Sendable {
  let gitBranch: String?
  let title: String?
  let lastAssistantText: String?
  let pendingToolName: String?
  let askUserQuestion: HudItemQuestion?
  let derivedState: String
  let stageComment: String?
  let lastEventAt: Date?
}

nonisolated struct ClaudeHookState: Equatable, Sendable {
  let sessionId: String
  let eventName: String
  let toolName: String?
  let notificationType: String?
  let message: String?
  let cwd: String?
  let updatedAt: Date?

  var derivedState: String {
    let lowerEvent = eventName.lowercased()
    if lowerEvent == "permissionrequest" { return "needs-input" }
    if lowerEvent == "notification", (notificationType ?? "").lowercased().contains("permission") {
      return "needs-input"
    }
    if lowerEvent == "userpromptsubmit" || lowerEvent == "pretooluse" {
      return "working"
    }
    if lowerEvent == "stop" { return "waiting" }
    if lowerEvent == "sessionend" { return "done" }
    return "idle"
  }

  var stageComment: String? {
    if let message, !message.isEmpty { return message }
    if derivedState == "needs-input", let toolName, !toolName.isEmpty {
      return "Waiting on approval: \(toolName)"
    }
    if derivedState == "working", let toolName, !toolName.isEmpty {
      return "Running \(toolName)…"
    }
    return nil
  }
}

nonisolated struct ClaudeClient: Sendable {
  let claudeExecutable: String
  let claudeDir: URL

  static let hookSnippet = #"""
{
  "hooks": {
    "PermissionRequest": [{ "hooks": [{ "type": "command", "command": "python3 -c 'import json,os,sys,time; d=json.load(sys.stdin); d[\"updated_at\"]=time.time(); p=os.path.expanduser(\"~/.claude/hud-state/\"+d.get(\"session_id\",\"latest\")+\".json\"); os.makedirs(os.path.dirname(p),exist_ok=True); open(p,\"w\").write(json.dumps(d))'" }] }],
    "PreToolUse": [{ "hooks": [{ "type": "command", "command": "python3 -c 'import json,os,sys,time; d=json.load(sys.stdin); d[\"updated_at\"]=time.time(); p=os.path.expanduser(\"~/.claude/hud-state/\"+d.get(\"session_id\",\"latest\")+\".json\"); os.makedirs(os.path.dirname(p),exist_ok=True); open(p,\"w\").write(json.dumps(d))'" }] }],
    "UserPromptSubmit": [{ "hooks": [{ "type": "command", "command": "python3 -c 'import json,os,sys,time; d=json.load(sys.stdin); d[\"updated_at\"]=time.time(); p=os.path.expanduser(\"~/.claude/hud-state/\"+d.get(\"session_id\",\"latest\")+\".json\"); os.makedirs(os.path.dirname(p),exist_ok=True); open(p,\"w\").write(json.dumps(d))'" }] }],
    "Stop": [{ "hooks": [{ "type": "command", "command": "python3 -c 'import json,os,sys,time; d=json.load(sys.stdin); d[\"updated_at\"]=time.time(); p=os.path.expanduser(\"~/.claude/hud-state/\"+d.get(\"session_id\",\"latest\")+\".json\"); os.makedirs(os.path.dirname(p),exist_ok=True); open(p,\"w\").write(json.dumps(d))'" }] }]
  }
}
"""#

  static let live: ClaudeClient = {
    let fm = FileManager.default
    let home = fm.homeDirectoryForCurrentUser
    let envExecutable = ProcessInfo.processInfo.environment["CLAUDE_CLI_COMMAND"]?
      .trimmingCharacters(in: .whitespacesAndNewlines)
    let resolvedExecutable: String
    if let envExecutable, !envExecutable.isEmpty {
      resolvedExecutable = envExecutable
    } else {
      let candidates = [
        home.appending(path: ".local/bin/claude").path,
        "/opt/homebrew/bin/claude",
        "/usr/local/bin/claude"
      ]
      resolvedExecutable = candidates.first(where: { fm.isExecutableFile(atPath: $0) }) ?? "claude"
    }

    let envDir = ProcessInfo.processInfo.environment["CLAUDE_CONFIG_DIR"]?
      .trimmingCharacters(in: .whitespacesAndNewlines)
    let resolvedDir: URL
    if let envDir, !envDir.isEmpty {
      resolvedDir = URL(fileURLWithPath: NSString(string: envDir).expandingTildeInPath)
    } else {
      resolvedDir = home.appending(path: ".claude")
    }

    return ClaudeClient(claudeExecutable: resolvedExecutable, claudeDir: resolvedDir)
  }()

  func loadCoreData(settings: HudSettings) async -> CoreHudPayload {
    async let cliAgentsTask = loadAgentsFromCLI()
    let cliAgents = await cliAgentsTask
    let liveSessions = loadLiveSessionRecords()
    let hookStates = loadHookStates()
    let taskItems = loadTaskAndTodoItems(issueUrlTemplate: settings.issueUrlTemplate)

    var agentsBySession = Dictionary(uniqueKeysWithValues: cliAgents.compactMap { agent -> (String, HudAgent)? in
      guard let sid = agent.resumeSessionId ?? agent.orcaSessionId else { return nil }
      return (sid, agent)
    })

    var sessionItems: [HudItem] = []

    for record in liveSessions {
      let transcriptInfo = readTranscriptHint(cwd: record.cwd, sessionId: record.sessionId)
      let hook = hookStates[record.sessionId]
      let useHook = hook.map { hookState in
        guard let hookAt = hookState.updatedAt else { return true }
        guard let txAt = transcriptInfo?.lastEventAt else { return true }
        return hookAt >= txAt
      } ?? false

      let state: String
      let stageComment: String?
      let updatedAt: Date?
      if useHook, let hook {
        state = hook.derivedState
        stageComment = hook.stageComment ?? transcriptInfo?.stageComment
        updatedAt = hook.updatedAt ?? transcriptInfo?.lastEventAt ?? record.startedAt
      } else if let tx = transcriptInfo {
        state = tx.derivedState
        stageComment = tx.stageComment
        updatedAt = tx.lastEventAt ?? record.startedAt
      } else {
        state = "idle"
        stageComment = "Active session"
        updatedAt = record.startedAt
      }

      let projectLabel = URL(fileURLWithPath: record.cwd).lastPathComponent
      let existing = agentsBySession[record.sessionId]
      let title = record.name ?? transcriptInfo?.title ?? existing?.title ?? (projectLabel.isEmpty ? "Claude session" : projectLabel)
      let branch = transcriptInfo?.gitBranch ?? existing?.branch
      let agent = HudAgent(
        orcaSessionId: existing?.orcaSessionId,
        paneKey: existing?.paneKey,
        title: title,
        agent: "claude",
        state: state,
        workspace: projectLabel.isEmpty ? existing?.workspace : projectLabel,
        branch: branch,
        stageComment: stageComment ?? existing?.stageComment,
        lastMessage: transcriptInfo?.lastAssistantText ?? existing?.lastMessage,
        stateStartedAt: updatedAt ?? existing?.stateStartedAt ?? record.startedAt,
        workingDirectory: record.cwd,
        resumeSessionId: record.sessionId
      )
      agentsBySession[record.sessionId] = agent

      // Surface Claude sessions needing input or actively running without a matching task item.
      let hasMatchingTask = taskItems.contains { item in
        item.resumeSessionId == record.sessionId ||
          (item.workingDirectory != nil && item.workingDirectory == record.cwd && !item.isClosed)
      }
      if state == "needs-input" || (state == "working" && !hasMatchingTask) {
        let issueKey = extractIssueKey(from: [title, branch, stageComment])
        let issueUrl = resolveIssueUrl(explicit: nil, key: issueKey, template: settings.issueUrlTemplate)
        let status = state == "needs-input" ? "needs_you" : "in_progress"
        let item = HudItem(
          uid: "claude-session-\(record.sessionId)",
          number: nil,
          bot: "claude",
          title: title,
          status: status,
          note: stageComment,
          wait: nil,
          question: nil,
          chat: nil,
          links: nil,
          updatedAt: updatedAt,
          issueKey: issueKey,
          issueUrl: issueUrl,
          itemQuestion: transcriptInfo?.askUserQuestion,
          workingDirectory: record.cwd,
          resumeSessionId: record.sessionId
        )
        sessionItems.append(item)
      }
    }

    // Merge hook states for sessions reported only by `claude agents --all --json`.
    for (sid, hook) in hookStates where agentsBySession[sid] != nil && !liveSessions.contains(where: { $0.sessionId == sid }) {
      guard let prev = agentsBySession[sid] else { continue }
      let hookState = hook.derivedState
      if hookState == "idle" { continue }
      agentsBySession[sid] = HudAgent(
        orcaSessionId: prev.orcaSessionId,
        paneKey: prev.paneKey,
        title: prev.title,
        agent: "claude",
        state: hookState,
        workspace: prev.workspace,
        branch: prev.branch,
        stageComment: hook.stageComment ?? prev.stageComment,
        lastMessage: prev.lastMessage,
        stateStartedAt: hook.updatedAt ?? prev.stateStartedAt,
        workingDirectory: prev.workingDirectory ?? hook.cwd,
        resumeSessionId: sid
      )
    }

    let sortedAgents = Array(agentsBySession.values).sorted { lhs, rhs in
      if lhs.sortRank != rhs.sortRank { return lhs.sortRank < rhs.sortRank }
      return (rhs.stateStartedAt ?? .distantPast) < (lhs.stateStartedAt ?? .distantPast)
    }

    let combinedItems = sessionItems + taskItems
    let threshold = settings.stallThresholdMinutes ?? 25
    let stalledItems = applyStallDetection(items: combinedItems, agents: sortedAgents, thresholdMinutes: threshold)
      .sorted { lhs, rhs in
        if lhs.sortRank != rhs.sortRank { return lhs.sortRank < rhs.sortRank }
        return (rhs.updatedAt ?? .distantPast) < (lhs.updatedAt ?? .distantPast)
      }

    let schedules = loadSchedules()

    return CoreHudPayload(
      settings: settings,
      items: stalledItems,
      questions: [],
      agents: sortedAgents,
      automations: schedules
    )
  }

  private func loadAgentsFromCLI() async -> [HudAgent] {
    guard let data = try? await runClaude(["agents", "--all", "--json"]) else {
      return []
    }
    return parseClaudeAgentsJSON(data)
  }

  @concurrent
  private func runClaude(_ args: [String]) async throws -> Data {
    try runProcessSync(executable: claudeExecutable, args: args)
  }

  private func loadLiveSessionRecords() -> [ClaudeSessionRecord] {
    let sessionsDir = claudeDir.appending(path: "sessions")
    guard let entries = try? FileManager.default.contentsOfDirectory(at: sessionsDir, includingPropertiesForKeys: nil) else {
      return []
    }
    var records: [ClaudeSessionRecord] = []
    for url in entries where url.pathExtension == "json" {
      guard let data = try? Data(contentsOf: url),
            let record = parseClaudeSessionFile(data),
            isProcessAlive(record.pid) else {
        continue
      }
      records.append(record)
    }
    return records
  }

  private func isProcessAlive(_ pid: Int) -> Bool {
    guard pid > 0, pid <= Int(Int32.max) else { return false }
    if kill(pid_t(pid), 0) == 0 { return true }
    return errno == EPERM
  }

  private func loadHookStates() -> [String: ClaudeHookState] {
    let stateDir = claudeDir.appending(path: "hud-state")
    guard let entries = try? FileManager.default.contentsOfDirectory(
      at: stateDir,
      includingPropertiesForKeys: [.contentModificationDateKey]
    ) else {
      return [:]
    }
    var map: [String: ClaudeHookState] = [:]
    for url in entries where url.pathExtension == "json" {
      guard let data = try? Data(contentsOf: url),
            let parsed = parseClaudeHookState(data) else {
        continue
      }
      map[parsed.sessionId] = parsed
    }
    return map
  }

  private func readTranscriptHint(cwd: String, sessionId: String) -> ClaudeTranscriptHint? {
    let encodedCwd = encodeClaudeProjectDir(cwd)
    let transcriptURL = claudeDir
      .appending(path: "projects")
      .appending(path: encodedCwd)
      .appending(path: "\(sessionId).jsonl")
    guard let attrs = try? FileManager.default.attributesOfItem(atPath: transcriptURL.path),
          let handle = try? FileHandle(forReadingFrom: transcriptURL) else {
      return nil
    }
    defer { try? handle.close() }

    let fileSize = (attrs[.size] as? NSNumber)?.uint64Value ?? 0
    let maxBytes: UInt64 = 65_536
    let offset = fileSize > maxBytes ? (fileSize - maxBytes) : 0
    if offset > 0 {
      try? handle.seek(toOffset: offset)
    }
    guard let data = try? handle.readToEnd(), !data.isEmpty else {
      return nil
    }
    let mtime = (attrs[.modificationDate] as? Date) ?? Date()
    return parseClaudeTranscriptTail(data, fileModifiedAt: mtime)
  }

  private func loadTaskAndTodoItems(issueUrlTemplate: String?) -> [HudItem] {
    let fm = FileManager.default
    var items: [HudItem] = []

    // ~/.claude/tasks/<group>/*.json
    let tasksDir = claudeDir.appending(path: "tasks")
    if let groups = try? fm.contentsOfDirectory(at: tasksDir, includingPropertiesForKeys: nil) {
      for groupURL in groups {
        let groupName = groupURL.lastPathComponent
        guard let files = try? fm.contentsOfDirectory(at: groupURL, includingPropertiesForKeys: [.contentModificationDateKey]) else {
          continue
        }
        for fileURL in files where fileURL.pathExtension == "json" {
          guard let data = try? Data(contentsOf: fileURL) else { continue }
          var parsed = parseClaudeTaskFile(data, groupName: groupName, issueUrlTemplate: issueUrlTemplate)
          let mtime = (try? fileURL.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate
          for index in parsed.indices where parsed[index].updatedAt == nil {
            parsed[index].updatedAt = mtime
          }
          items.append(contentsOf: parsed)
        }
      }
    }

    // ~/.claude/todos/*.json (recent 24h only to avoid stale lists)
    let todosDir = claudeDir.appending(path: "todos")
    let cutoff = Date().addingTimeInterval(-86_400)
    if let todoFiles = try? fm.contentsOfDirectory(at: todosDir, includingPropertiesForKeys: [.contentModificationDateKey]) {
      for fileURL in todoFiles where fileURL.pathExtension == "json" {
        let mtime = (try? fileURL.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate
        if let mtime, mtime < cutoff { continue }
        guard let data = try? Data(contentsOf: fileURL) else { continue }
        let name = fileURL.deletingPathExtension().lastPathComponent
        var parsed = parseClaudeTaskFile(data, groupName: name, issueUrlTemplate: issueUrlTemplate)
        for index in parsed.indices where parsed[index].updatedAt == nil {
          parsed[index].updatedAt = mtime
        }
        items.append(contentsOf: parsed)
      }
    }

    return items
  }

  private func loadSchedules() -> [HudAutomation] {
    let schedulesDir = claudeDir.appending(path: "schedules")
    guard let files = try? FileManager.default.contentsOfDirectory(at: schedulesDir, includingPropertiesForKeys: nil) else {
      return []
    }
    var automations: [HudAutomation] = []
    for url in files where url.pathExtension == "json" {
      guard let data = try? Data(contentsOf: url),
            let obj = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any],
            let name = claudeNonEmpty(obj["name"]) ?? claudeNonEmpty(obj["title"]) else {
        continue
      }
      let id = claudeNonEmpty(obj["id"]) ?? url.deletingPathExtension().lastPathComponent
      let cron = claudeNonEmpty(obj["cron"]) ?? claudeNonEmpty(obj["schedule"]) ?? claudeNonEmpty(obj["rrule"])
      let enabled = (obj["enabled"] as? Bool) ?? true
      automations.append(HudAutomation(
        id: "claude-\(id)",
        name: name,
        agentId: "claude",
        rrule: cron,
        on: nil,
        once: nil,
        nextRunAt: nil,
        lastRunAt: nil,
        enabled: enabled,
        bot: nil
      ))
    }
    return automations
  }
}

// MARK: - Pure Nonisolated Parsers

nonisolated func encodeClaudeProjectDir(_ cwd: String) -> String {
  cwd.replacingOccurrences(of: #"[^A-Za-z0-9]"#, with: "-", options: .regularExpression)
}

nonisolated func parseClaudeAgentsJSON(_ data: Data) -> [HudAgent] {
  guard let jsonObject = try? JSONSerialization.jsonObject(with: data) else { return [] }
  let rows: [[String: Any]]
  if let array = jsonObject as? [[String: Any]] {
    rows = array
  } else if let dict = jsonObject as? [String: Any] {
    rows = (dict["agents"] as? [[String: Any]]) ?? (dict["sessions"] as? [[String: Any]]) ?? []
  } else {
    return []
  }

  var results: [HudAgent] = []
  for row in rows {
    let sessionId = claudeNonEmpty(row["sessionId"])
      ?? claudeNonEmpty(row["session_id"])
      ?? claudeNonEmpty(row["id"])
    let cwd = claudeNonEmpty(row["cwd"])
      ?? claudeNonEmpty(row["workingDir"])
      ?? claudeNonEmpty(row["path"])
    let workspace = cwd.map { URL(fileURLWithPath: $0).lastPathComponent }
      ?? claudeNonEmpty(row["workspace"])
    let title = claudeNonEmpty(row["name"])
      ?? claudeNonEmpty(row["title"])
      ?? claudeNonEmpty(row["summary"])
      ?? workspace
      ?? sessionId
    guard let title else { continue }
    let branch = claudeNonEmpty(row["branch"]) ?? claudeNonEmpty(row["gitBranch"])
    let rawState = claudeNonEmpty(row["status"]) ?? claudeNonEmpty(row["state"]) ?? "idle"
    let lastMsg = claudeNonEmpty(row["lastAssistantMessage"])
      ?? claudeNonEmpty(row["lastMessage"])
      ?? claudeNonEmpty(row["prompt"])
    let startedAt = claudeFlexibleDate(row["updatedAt"])
      ?? claudeFlexibleDate(row["lastActivityAt"])
      ?? claudeFlexibleDate(row["startedAt"])

    results.append(HudAgent(
      orcaSessionId: sessionId,
      paneKey: nil,
      title: title,
      agent: "claude",
      state: normalizeClaudeRawState(rawState),
      workspace: workspace,
      branch: branch,
      stageComment: nil,
      lastMessage: lastMsg,
      stateStartedAt: startedAt,
      workingDirectory: cwd,
      resumeSessionId: sessionId
    ))
  }
  return results
}

nonisolated func parseClaudeSessionFile(_ data: Data) -> ClaudeSessionRecord? {
  guard let dict = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else { return nil }
  let pidValue: Int?
  if let intPid = dict["pid"] as? Int {
    pidValue = intPid
  } else if let doublePid = dict["pid"] as? Double {
    pidValue = Int(doublePid)
  } else {
    pidValue = nil
  }
  guard let pid = pidValue,
        let sessionId = claudeNonEmpty(dict["sessionId"]) ?? claudeNonEmpty(dict["session_id"]),
        let cwd = claudeNonEmpty(dict["cwd"]) else {
    return nil
  }
  return ClaudeSessionRecord(
    pid: pid,
    sessionId: sessionId,
    cwd: cwd,
    startedAt: claudeFlexibleDate(dict["startedAt"]),
    kind: claudeNonEmpty(dict["kind"]),
    entrypoint: claudeNonEmpty(dict["entrypoint"]),
    name: claudeNonEmpty(dict["name"]) ?? claudeNonEmpty(dict["title"])
  )
}

nonisolated func parseClaudeTranscriptTail(_ data: Data, fileModifiedAt: Date, now: Date = Date()) -> ClaudeTranscriptHint {
  let raw = String(decoding: data, as: UTF8.self)
  let lines = raw.components(separatedBy: .newlines).filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }

  var gitBranch: String?
  var title: String?
  var lastAssistantText: String?
  var lastEventAt: Date?
  var lastEntryType: String?
  var toolUsesById: [String: (name: String, input: [String: Any]?)] = [:]
  var answeredToolIds = Set<String>()
  var orderedToolIds: [String] = []

  for line in lines {
    guard let lineData = line.data(using: .utf8),
          let dict = (try? JSONSerialization.jsonObject(with: lineData)) as? [String: Any] else {
      continue
    }
    if let b = claudeNonEmpty(dict["gitBranch"]) { gitBranch = b }
    if let t = claudeNonEmpty(dict["customTitle"]) ?? claudeNonEmpty(dict["slug"]) { title = t }
    if let ts = claudeFlexibleDate(dict["timestamp"]) { lastEventAt = ts }

    let type = claudeNonEmpty(dict["type"])?.lowercased()
    if type == "assistant" || type == "user" {
      lastEntryType = type
    }

    if let message = dict["message"] as? [String: Any] {
      if let contentString = claudeNonEmpty(message["content"]), type == "assistant" {
        lastAssistantText = contentString
      } else if let contentArray = message["content"] as? [[String: Any]] {
        for block in contentArray {
          let blockType = claudeNonEmpty(block["type"])?.lowercased()
          if blockType == "text", type == "assistant", let text = claudeNonEmpty(block["text"]) {
            lastAssistantText = text
          } else if blockType == "tool_use",
                    let toolId = claudeNonEmpty(block["id"]),
                    let toolName = claudeNonEmpty(block["name"]) {
            toolUsesById[toolId] = (toolName, block["input"] as? [String: Any])
            orderedToolIds.append(toolId)
          } else if blockType == "tool_result",
                    let toolUseId = claudeNonEmpty(block["tool_use_id"]) {
            answeredToolIds.insert(toolUseId)
          }
        }
      }
    }
  }

  let pendingToolId = orderedToolIds.reversed().first { !answeredToolIds.contains($0) }
  let pendingTool = pendingToolId.flatMap { toolUsesById[$0] }
  let askUserQuestion = pendingTool.flatMap { tool -> HudItemQuestion? in
    guard tool.name == "AskUserQuestion" else { return nil }
    return parseAskUserQuestionInput(tool.input)
  }

  let age = max(0, now.timeIntervalSince(lastEventAt ?? fileModifiedAt))
  let derivedState: String
  let stageComment: String?
  if askUserQuestion != nil {
    derivedState = "needs-input"
    stageComment = askUserQuestion?.prompts.first?.prompt ?? "Claude asked a question"
  } else if let pendingTool {
    if age >= 12 {
      derivedState = "needs-input"
      stageComment = "Waiting on approval: \(pendingTool.name)"
    } else {
      derivedState = "working"
      stageComment = "Running \(pendingTool.name)…"
    }
  } else if lastEntryType == "user" && age <= 90 {
    derivedState = "working"
    stageComment = "Thinking…"
  } else if lastEntryType == "assistant" && age <= 300 {
    derivedState = "waiting"
    stageComment = lastAssistantText.map { summarizeText($0, limit: 110) }
  } else {
    derivedState = "idle"
    stageComment = lastAssistantText.map { summarizeText($0, limit: 110) }
  }

  return ClaudeTranscriptHint(
    gitBranch: gitBranch,
    title: title,
    lastAssistantText: lastAssistantText,
    pendingToolName: pendingTool?.name,
    askUserQuestion: askUserQuestion,
    derivedState: derivedState,
    stageComment: stageComment,
    lastEventAt: lastEventAt
  )
}

nonisolated func parseClaudeHookState(_ data: Data) -> ClaudeHookState? {
  guard let dict = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else { return nil }
  let eventName = claudeNonEmpty(dict["hook_event_name"]) ?? claudeNonEmpty(dict["event"])
  guard let sessionId = claudeNonEmpty(dict["session_id"]) ?? claudeNonEmpty(dict["sessionId"]),
        let eventName else {
    return nil
  }
  return ClaudeHookState(
    sessionId: sessionId,
    eventName: eventName,
    toolName: claudeNonEmpty(dict["tool_name"]) ?? claudeNonEmpty(dict["toolName"]),
    notificationType: claudeNonEmpty(dict["notification_type"]) ?? claudeNonEmpty(dict["notificationType"]),
    message: claudeNonEmpty(dict["message"]),
    cwd: claudeNonEmpty(dict["cwd"]),
    updatedAt: claudeFlexibleDate(dict["updated_at"]) ?? claudeFlexibleDate(dict["timestamp"])
  )
}

nonisolated func parseClaudeTaskFile(_ data: Data, groupName: String, issueUrlTemplate: String?) -> [HudItem] {
  guard let jsonObject = try? JSONSerialization.jsonObject(with: data) else { return [] }
  let dicts: [[String: Any]]
  if let array = jsonObject as? [[String: Any]] {
    dicts = array
  } else if let dict = jsonObject as? [String: Any] {
    dicts = [dict]
  } else {
    return []
  }

  var items: [HudItem] = []
  for (index, dict) in dicts.enumerated() {
    guard let subject = claudeNonEmpty(dict["subject"]) ?? claudeNonEmpty(dict["content"]) ?? claudeNonEmpty(dict["title"]) else {
      continue
    }
    let rawId = claudeNonEmpty(dict["id"]) ?? "\(index + 1)"
    let rawStatus = (claudeNonEmpty(dict["status"]) ?? "pending").lowercased()
    let blockedBy = (dict["blockedBy"] as? [Any]) ?? []

    let mappedStatus: String
    switch rawStatus {
    case "in_progress", "in-progress", "active", "working":
      mappedStatus = "in_progress"
    case "completed", "done", "closed":
      mappedStatus = "done"
    case "canceled", "cancelled":
      mappedStatus = "canceled"
    default:
      mappedStatus = blockedBy.isEmpty ? "planned" : "waiting"
    }

    let description = claudeNonEmpty(dict["activeForm"]) ?? claudeNonEmpty(dict["description"])
    let owner = claudeNonEmpty(dict["owner"]) ?? "claude"
    let issueKey = extractIssueKey(from: [subject, description])
    let issueUrl = resolveIssueUrl(explicit: nil, key: issueKey, template: issueUrlTemplate)

    items.append(HudItem(
      uid: "claude-task-\(groupName)-\(rawId)",
      number: Int(rawId),
      bot: owner,
      title: subject,
      status: mappedStatus,
      note: description,
      wait: nil,
      question: nil,
      chat: nil,
      links: nil,
      updatedAt: claudeFlexibleDate(dict["updatedAt"]),
      issueKey: issueKey,
      issueUrl: issueUrl
    ))
  }
  return items
}

// MARK: - Private Helpers

private nonisolated func parseAskUserQuestionInput(_ input: [String: Any]?) -> HudItemQuestion? {
  guard let input else { return nil }
  let questionRows = (input["questions"] as? [[String: Any]]) ?? []
  var prompts: [HudItemPrompt] = []

  for row in questionRows {
    guard let prompt = claudeNonEmpty(row["question"]) ?? claudeNonEmpty(row["prompt"]) else { continue }
    let rawOptions = (row["options"] as? [Any]) ?? []
    var choices: [HudItemQuestionChoice] = []
    for option in rawOptions {
      if let label = claudeNonEmpty(option) {
        choices.append(HudItemQuestionChoice(label: label, recommended: false))
      } else if let dict = option as? [String: Any],
                let label = claudeNonEmpty(dict["label"]) ?? claudeNonEmpty(dict["title"]) {
        let recommended = (dict["recommended"] as? Bool) == true || label.lowercased().contains("(recommended)")
        choices.append(HudItemQuestionChoice(label: label, recommended: recommended))
      }
    }
    prompts.append(HudItemPrompt(prompt: prompt, options: choices))
  }
  guard !prompts.isEmpty else { return nil }
  return HudItemQuestion(context: nil, prompts: prompts)
}

private nonisolated func normalizeClaudeRawState(_ raw: String) -> String {
  switch raw.lowercased() {
  case "running", "active", "working", "busy": return "working"
  case "blocked", "needs_input", "needs-input", "waiting_approval", "permission": return "needs-input"
  case "waiting", "paused": return "waiting"
  case "completed", "done", "finished", "exited": return "done"
  default: return "idle"
  }
}

private nonisolated func claudeNonEmpty(_ value: Any?) -> String? {
  guard let text = value as? String else { return nil }
  let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
  return trimmed.isEmpty ? nil : trimmed
}

private nonisolated func claudeFlexibleDate(_ value: Any?) -> Date? {
  if let num = value as? Double, num.isFinite {
    return Date(timeIntervalSince1970: (num > 0 && num < 10_000_000_000) ? num : (num / 1000.0))
  }
  if let num = value as? Int {
    let d = Double(num)
    return Date(timeIntervalSince1970: (d > 0 && d < 10_000_000_000) ? d : (d / 1000.0))
  }
  if let str = value as? String {
    let trimmed = str.trimmingCharacters(in: .whitespacesAndNewlines)
    if let d = Double(trimmed), d.isFinite {
      return Date(timeIntervalSince1970: (d > 0 && d < 10_000_000_000) ? d : (d / 1000.0))
    }
    let iso = ISO8601DateFormatter()
    iso.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
    if let date = iso.date(from: trimmed) { return date }
    iso.formatOptions = [.withInternetDateTime]
    return iso.date(from: trimmed)
  }
  return nil
}
