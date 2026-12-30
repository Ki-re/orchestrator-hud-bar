import Foundation

private nonisolated func expect(_ condition: @autoclosure () -> Bool, _ message: String) {
  precondition(condition(), message)
}

// 1. Bot item parsing + needs_you detection
let itemData = Data(#"{"ok":true,"result":{"items":[{"number":12,"title":"APP-42 Add rate limiter","status":"needs_you","wait":{"text":"Choose a rollout"},"chat":{"id":"chat-9"},"links":[{"kind":"dispatch","ref":"ctx_abc"},{"url":"https://github.com/acme/api/pull/88"}]}]}}"#.utf8)
let items = try decodeOrcaResult(ItemsResult.self, from: itemData).items
expect(items.count == 1, "Expected one bot item")
expect(items[0].id == "12", "Bot item number was not preserved")
expect(items[0].needsInput, "Needs You was not detected")
expect(items[0].detail == "Choose a rollout", "wait.text was not preserved")
expect(items[0].chatId == "chat-9", "chat.id was not preserved")
expect(items[0].issueKey == "APP-42", "Issue key was not extracted")
expect(items[0].prUrls == ["https://github.com/acme/api/pull/88"], "PR URL was not extracted")
expect(items[0].dispatchIds == ["ctx_abc"], "Dispatch ID was not extracted")

// 2. Structured bot-item question parsing (direct + events history fallback)
let directQuestionData = Data(#"{"ok":true,"result":{"item":{"question":{"context":"Line one context.\n\nMore details.","questions":[{"prompt":"Pick rollout?","recommended":0,"options":["Soft warn | Log violations first","Hard block"]},{"prompt":"Include IP?","options":[{"label":"No","detail":"API key limits only","recommended":true},{"label":"Yes"}]}]}}}}"#.utf8)
let directQuestion = parseBotItemQuestion(from: directQuestionData)
expect(directQuestion != nil, "Direct structured question failed to parse")
expect(directQuestion?.prompts.count == 2, "Expected two prompts")
expect(directQuestion?.prompts[0].options[0].label == "Soft warn", "Pipe-delimited option label failed")
expect(directQuestion?.prompts[0].options[0].detail == "Log violations first", "Pipe-delimited option detail failed")
expect(directQuestion?.prompts[0].options[0].recommended == true, "Numeric recommended index failed")
expect(directQuestion?.prompts[0].options[1].recommended == false, "Non-recommended option marked true")
expect(directQuestion?.prompts[1].options[0].detail == "API key limits only", "Object option detail failed")
expect(directQuestion?.prompts[1].options[0].recommended == true, "Boolean recommended flag failed")

let historyQuestionData = Data(#"{"ok":true,"result":{"item":{"status":"needs_you"},"events":[{"data":{"ask":{"context":"Historical ask context","decisions":[{"question":"Deploy now?","recommended":"Later","options":["Now","Later"]}]}}}]}}"#.utf8)
let historyQuestion = parseBotItemQuestion(from: historyQuestionData)
expect(historyQuestion?.context == "Historical ask context", "History fallback context failed")
expect(historyQuestion?.prompts.first?.options[1].recommended == true, "String recommended match failed")

// 3. Pending orchestration questions + linking
let inboxData = Data(#"{"ok":true,"result":{"messages":[{"id":"q1","type":"question","question_status":"pending","from_handle":"dispatch:ctx_abc","to_handle":"run:run_9","subject":"Question","body":"Need rollout confirmation for APP-42","payload":"{\"options\":[\"Soft warn\",\"Hard block\"]}","created_at":1700000200},{"id":"q2","type":"question","question_status":"answered","body":"Should be ignored"}]}}"#.utf8)
let parsedQuestions = parsePendingQuestions(from: inboxData)
expect(parsedQuestions.count == 1, "Only pending questions should be returned")
expect(parsedQuestions[0].dispatchId == "ctx_abc", "Dispatch ID missing from question")
expect(parsedQuestions[0].runId == "run_9", "Run ID missing from question")
expect(parsedQuestions[0].options == ["Soft warn", "Hard block"], "Question options missing")
let linked = linkItemsAndQuestions(items: items, questions: parsedQuestions, automations: [])
expect(linked.questions[0].itemId == items[0].linkKey, "Question did not link to matching bot item")
expect(linked.items[0].questionIds == ["q1"], "Item did not record linked question ID")

// 4. Watcher vs schedule classification & agent state distinction
let automationData = Data(#"{"ok":true,"result":{"automations":[{"id":"watch-1","name":"PR acme/api#88","agentId":"antigravity","enabled":true,"once":{"by":1700000300000},"on":[{"source":"github","event":"ci_finished"},{"source":"github","event":"review"}]},{"id":"schedule-1","name":"Weekday sweep","agentId":"claude","rrule":"30 9 * * 1-5","nextRunAt":1700000200000,"enabled":true}]}}"#.utf8)
let automations = try decodeOrcaResult(AutomationsResult.self, from: automationData).automations
expect(automations[0].isWatcher, "PR watcher was not classified as a watcher")
expect(automations[0].agent == "antigravity", "Watcher agent was not preserved")
expect(automations[0].triggerLabel == "ci finished · review", "Watcher triggers were not preserved")
expect(automations[0].deadline == Date(timeIntervalSince1970: 1_700_000_300), "Watcher deadline was not preserved")
expect(!automations[1].isWatcher, "Schedule was incorrectly classified as a watcher")
expect(automations[1].agent == "claude", "Schedule agent was not preserved")
expect(automations[1].schedule == "30 9 * * 1-5", "Cron schedule was not preserved")

let waitingAgent = HudAgent(orcaSessionId: "a-wait", paneKey: nil, title: "Waiting", agent: "claude", state: "waiting", workspace: "ws")
expect(waitingAgent.isWaiting && !waitingAgent.needsInput, "Waiting agent must not be mislabeled as needsInput")

// 5. Slot parsing across JSON array, wrapped object, and whitespace table
let slotArrayData = Data(#"[{"n":1,"project":"dev-stack","state":"running","base":false,"holder":null,"issue":null},{"n":8,"project":"dev-stack-8","state":"parked","base":true,"holder":null,"issue":"APP-42"}]"#.utf8)
let slots = try parseSlotOutput(slotArrayData, issueUrlTemplate: "https://linear.app/acme/issue/{key}")
expect(slots[0].displayNumber == "1", "Base slot label is not numeric")
expect(slots[0].isRunning, "Running slot was not detected")
expect(slots[1].displayNumber == "8", "Numbered slot label is not numeric")
expect(slots[1].isReserved, "base:true was not marked as reserved")
expect(slots[1].issue == "APP-42", "Slot issue was not preserved")
expect(slots[1].issueUrl == "https://linear.app/acme/issue/APP-42", "Slot issue URL template failed")

let wrappedSlotData = Data(#"{"slots":[{"slot":"stack","status":"running","holder":"base"},{"slot":"stack-2","status":"stopped","holder":"alice","task":"APP-99"}]}"#.utf8)
let wrappedSlots = try parseSlotOutput(wrappedSlotData)
expect(wrappedSlots.count == 2, "Wrapped slot JSON failed")
expect(wrappedSlots[0].displayNumber == "1", "Base sibling inference failed")
expect(wrappedSlots[0].isReserved, "base holder was not marked reserved")
expect(wrappedSlots[1].displayNumber == "2", "Suffix slot number failed")
expect(wrappedSlots[1].issueKey == "APP-99", "Wrapped slot issueKey failed")

let tableSlotData = Data("SLOT     STATUS   HOLDER  TASK\nstack    running  base    shared\nstack-3  stopped  -       APP-77\n".utf8)
let tableSlots = try parseSlotOutput(tableSlotData)
expect(tableSlots.count == 2, "Whitespace table slot parsing failed")
expect(tableSlots[0].displayNumber == "1", "Table base slot label failed")
expect(tableSlots[1].displayNumber == "3", "Table numbered slot label failed")

// 6. URL safety + stall detection + summary counts
expect(safeHttpURLString("javascript:alert(1)") == nil, "Non-HTTP URL must be rejected")
expect(resolveIssueUrl(explicit: "javascript:bad", key: "APP-1", template: "https://linear.app/acme/issue/{key}") == "https://linear.app/acme/issue/APP-1", "Unsafe explicit URL was not replaced")
expect(resolveIssueUrl(explicit: nil, key: "APP-1", template: "ftp://bad/{key}") == nil, "Unsafe template scheme must be rejected")

let now = Date(timeIntervalSince1970: 1_700_005_000)
let staleItem = HudItem(
  uid: "stale-1",
  number: 9,
  title: "APP-9 Old task",
  status: "in_progress",
  note: nil,
  wait: nil,
  question: nil,
  chat: nil,
  links: nil,
  updatedAt: now.addingTimeInterval(-35 * 60),
  issueKey: "APP-9"
)
let detected = applyStallDetection(items: [staleItem], agents: [], thresholdMinutes: 25, now: now)
expect(detected[0].stalled && detected[0].stallMinutes == 35, "Stall detection failed")

let snapshot = HudSnapshot(
  items: [
    HudItem(uid: nil, number: 1, title: "Needs input", status: "needs_you", note: nil, wait: nil, question: nil, chat: nil, links: nil),
    HudItem(uid: nil, number: 2, title: "Queued", status: "planned", note: nil, wait: nil, question: nil, chat: nil, links: nil)
  ],
  agents: [
    HudAgent(orcaSessionId: "session-1", paneKey: nil, title: "Worker", agent: "claude", state: "working", workspace: "slot-1")
  ],
  automations: [
    HudAutomation(id: "watch-1", name: "PR acme/api#88", agentId: "claude", rrule: nil, on: [HudTrigger(source: "github", event: "review")], once: nil, nextRunAt: nil, lastRunAt: nil, enabled: true, bot: nil),
    HudAutomation(id: "schedule-1", name: "Sweep", agentId: "claude", rrule: "30 9 * * 1-5", on: nil, once: nil, nextRunAt: nil, lastRunAt: nil, enabled: true, bot: nil)
  ],
  slots: [HudSlot(n: 1, project: "dev-stack", state: "running", holder: nil, issue: nil, base: false)],
  maxSlots: 9
)
expect(snapshot.needsYou == 1, "Incorrect input-request count")
expect(snapshot.working == 1, "Incorrect active-agent count")
expect(snapshot.queued == 1, "Incorrect queued count")
expect(snapshot.watchers.count == 1, "Incorrect watcher count")
expect(snapshot.schedules.count == 1, "Incorrect schedule count")
expect(snapshot.slotsRunning == 1, "Incorrect running-slot count")

// 7. Demo fixture synthetic-data sanity check
expect(!HudSnapshot.demo.items.isEmpty, "Demo snapshot must include sample items")
expect(HudSnapshot.demo.items.allSatisfy { ($0.issueKey ?? "").hasPrefix("APP-") }, "Demo issue keys should use synthetic APP- prefix")
expect(HudSnapshot.demo.watchers.allSatisfy { $0.name.contains("acme/api") }, "Demo watchers should use synthetic acme/api repo")
expect(HudSnapshot.demo.slots.allSatisfy { ($0.project ?? "").hasPrefix("dev-stack") }, "Demo slots should use synthetic dev-stack names")

// 8. Off-MainActor decoding regression check (matches -default-isolation MainActor runtime)
let bgGroup = DispatchGroup()
bgGroup.enter()
DispatchQueue.global(qos: .userInitiated).async {
  defer { bgGroup.leave() }
  do {
    let bgItems = try decodeOrcaResult(ItemsResult.self, from: itemData).items
    expect(bgItems.count == 1 && bgItems[0].issueKey == "APP-42", "Off-main-actor item decode failed")
    let bgAgentData = Data(#"{"ok":true,"result":{"agents":[{"orcaSessionId":"s-bg","title":"Worker","agent":"claude","state":"working","workspace":"slot-1"}]}}"#.utf8)
    let bgAgents = try decodeOrcaResult(AgentsResult.self, from: bgAgentData).agents
    expect(bgAgents.count == 1 && bgAgents[0].isWorking, "Off-main-actor agent decode failed")
    let bgAutos = try decodeOrcaResult(AutomationsResult.self, from: automationData).automations
    expect(bgAutos.count == 2, "Off-main-actor automation decode failed")
    let bgSlotsA = try parseSlotOutput(slotArrayData)
    let bgSlotsB = try parseSlotOutput(wrappedSlotData)
    let bgSlotsC = try parseSlotOutput(tableSlotData)
    expect(bgSlotsA.count == 2 && bgSlotsB.count == 2 && bgSlotsC.count == 2, "Off-main-actor slot decode failed")
    let bgQuestion = parseBotItemQuestion(from: directQuestionData)
    expect(bgQuestion?.prompts.count == 2 && bgQuestion?.prompts[0].options[0].detail == "Log violations first", "Off-main-actor question decode failed")
    expect(parsePendingQuestions(from: inboxData).count == 1, "Off-main-actor inbox decode failed")
  } catch {
    preconditionFailure("Off-main-actor decoding threw: \(error)")
  }
}
bgGroup.wait()

// 9. Claude Direct parsers
let claudeAgentsData = Data(#"[{"sessionId":"c-1","name":"API refactor","cwd":"/Users/dev/api-service","gitBranch":"feat/auth","status":"running","lastMessage":"Editing handler"}]"#.utf8)
let claudeAgents = parseClaudeAgentsJSON(claudeAgentsData)
expect(claudeAgents.count == 1, "Expected one Claude agent")
expect(claudeAgents[0].agent == "claude" && claudeAgents[0].isWorking, "Claude agent state mapping failed")
expect(claudeAgents[0].workspace == "api-service" && claudeAgents[0].branch == "feat/auth", "Claude agent workspace/branch failed")
expect(claudeAgents[0].resumeSessionId == "c-1", "Claude agent resumeSessionId missing")

let claudeSessionData = Data(#"{"pid":4242,"sessionId":"sess-abc","cwd":"/Users/dev/web-client","startedAt":1700000000000,"kind":"interactive","name":"Web UI"}"#.utf8)
let claudeSession = parseClaudeSessionFile(claudeSessionData)
expect(claudeSession?.pid == 4242 && claudeSession?.sessionId == "sess-abc", "Claude session file parsing failed")
expect(encodeClaudeProjectDir("/Users/dev/web_client") == "-Users-dev-web-client", "Claude project path encoding failed")

let txNow = Date(timeIntervalSince1970: 1_700_001_000)
let txAskLine = #"{"type":"assistant","gitBranch":"feat/cache","timestamp":1700000990,"message":{"content":[{"type":"tool_use","id":"t1","name":"AskUserQuestion","input":{"questions":[{"question":"Which cache?","options":[{"label":"In-memory (recommended)"},{"label":"Redis"}]}]}}]}}"#
let txAskHint = parseClaudeTranscriptTail(Data(txAskLine.utf8), fileModifiedAt: txNow.addingTimeInterval(-10), now: txNow)
expect(txAskHint.derivedState == "needs-input", "AskUserQuestion should mark needs-input")
expect(txAskHint.askUserQuestion?.prompts.count == 1, "AskUserQuestion prompt missing")
expect(txAskHint.askUserQuestion?.prompts[0].options[0].recommended == true, "AskUserQuestion recommended flag missing")

let txPendingOldLine = #"{"type":"assistant","timestamp":1700000980,"message":{"content":[{"type":"tool_use","id":"t2","name":"Bash","input":{"command":"npm test"}}]}}"#
let txApprovalHint = parseClaudeTranscriptTail(Data(txPendingOldLine.utf8), fileModifiedAt: txNow.addingTimeInterval(-20), now: txNow)
expect(txApprovalHint.derivedState == "needs-input" && txApprovalHint.pendingToolName == "Bash", "Stale tool_use should flag waiting approval")

let txWorkingHint = parseClaudeTranscriptTail(Data(txPendingOldLine.utf8), fileModifiedAt: txNow.addingTimeInterval(-5), now: txNow.addingTimeInterval(-15))
expect(txWorkingHint.derivedState == "working", "Fresh tool_use should stay working")

let txDoneLines = [
  #"{"type":"assistant","timestamp":1700000990,"message":{"content":[{"type":"tool_use","id":"t3","name":"Read"}]}}"#,
  #"{"type":"user","timestamp":1700000992,"message":{"content":[{"type":"tool_result","tool_use_id":"t3","content":"ok"}]}}"#,
  #"{"type":"assistant","timestamp":1700000995,"message":{"content":[{"type":"text","text":"All done with review."}]}}"#
].joined(separator: "\n")
let txDoneHint = parseClaudeTranscriptTail(Data(txDoneLines.utf8), fileModifiedAt: txNow.addingTimeInterval(-5), now: txNow)
expect(txDoneHint.derivedState == "waiting" && txDoneHint.lastAssistantText == "All done with review.", "Completed assistant turn should wait")

let hookPermData = Data(#"{"session_id":"sess-abc","hook_event_name":"PermissionRequest","tool_name":"Bash"}"#.utf8)
let hookPerm = parseClaudeHookState(hookPermData)
expect(hookPerm?.derivedState == "needs-input" && hookPerm?.stageComment == "Waiting on approval: Bash", "Hook PermissionRequest failed")

let hookStopData = Data(#"{"session_id":"sess-abc","hook_event_name":"Stop","message":"Ready"}"#.utf8)
expect(parseClaudeHookState(hookStopData)?.derivedState == "waiting", "Hook Stop failed")

let claudeTaskObjData = Data(#"{"id":"7","subject":"APP-77 Wire retry hook","status":"in_progress","activeForm":"Updating hook","owner":"claude"}"#.utf8)
let parsedClaudeTask = parseClaudeTaskFile(claudeTaskObjData, groupName: "grp", issueUrlTemplate: "https://linear.app/acme/issue/{key}")
expect(parsedClaudeTask.count == 1 && parsedClaudeTask[0].issueKey == "APP-77", "Claude single task parsing failed")
expect(parsedClaudeTask[0].issueUrl == "https://linear.app/acme/issue/APP-77", "Claude task issue URL failed")

let claudeTodoArrayData = Data(#"[{"content":"First step","status":"pending","blockedBy":["1"]},{"content":"Second step","status":"completed"}]"#.utf8)
let parsedTodos = parseClaudeTaskFile(claudeTodoArrayData, groupName: "todo", issueUrlTemplate: nil)
expect(parsedTodos.count == 2 && parsedTodos[0].isWaiting && parsedTodos[1].isClosed, "Claude todo array parsing failed")

// 10. Off-MainActor Claude parsing + claudeDemo synthetic invariants
let bgClaudeGroup = DispatchGroup()
bgClaudeGroup.enter()
DispatchQueue.global(qos: .userInitiated).async {
  defer { bgClaudeGroup.leave() }
  expect(parseClaudeAgentsJSON(claudeAgentsData).count == 1, "Off-main-actor Claude agents decode failed")
  expect(parseClaudeSessionFile(claudeSessionData)?.pid == 4242, "Off-main-actor Claude session decode failed")
  expect(parseClaudeTranscriptTail(Data(txAskLine.utf8), fileModifiedAt: txNow, now: txNow).derivedState == "needs-input", "Off-main-actor transcript decode failed")
  expect(parseClaudeHookState(hookPermData)?.derivedState == "needs-input", "Off-main-actor hook decode failed")
  expect(parseClaudeTaskFile(claudeTaskObjData, groupName: "grp", issueUrlTemplate: nil).count == 1, "Off-main-actor task decode failed")
}
bgClaudeGroup.wait()

expect(!HudSnapshot.claudeDemo.items.isEmpty && !HudSnapshot.claudeDemo.agents.isEmpty, "claudeDemo must include sample items and agents")
expect(HudSnapshot.claudeDemo.items.allSatisfy { ($0.issueKey ?? "").hasPrefix("APP-") }, "claudeDemo issue keys must use APP- prefix")

// 11. includeWorkerQuestions settings decoding, Dispatcher-only Needs input, and agent deduplication
let settingsDefaultData = Data(#"{"botFilter":"Dispatcher"}"#.utf8)
let settingsDefault = try JSONDecoder().decode(HudSettings.self, from: settingsDefaultData)
expect(settingsDefault.includeWorkerQuestions == nil, "Missing includeWorkerQuestions should decode as nil")

let settingsTrueData = Data(#"{"includeWorkerQuestions":true}"#.utf8)
let settingsTrue = try JSONDecoder().decode(HudSettings.self, from: settingsTrueData)
expect(settingsTrue.includeWorkerQuestions == true, "includeWorkerQuestions:true failed to decode")

let settingsFalseData = Data(#"{"includeWorkerQuestions":false}"#.utf8)
let settingsFalse = try JSONDecoder().decode(HudSettings.self, from: settingsFalseData)
expect(settingsFalse.includeWorkerQuestions == false, "includeWorkerQuestions:false failed to decode")

let bgSettingsGroup = DispatchGroup()
bgSettingsGroup.enter()
DispatchQueue.global(qos: .userInitiated).async {
  defer { bgSettingsGroup.leave() }
  do {
    let decoded = try JSONDecoder().decode(HudSettings.self, from: settingsTrueData)
    expect(decoded.includeWorkerQuestions == true, "Off-main-actor HudSettings decode failed")
  } catch {
    preconditionFailure("Off-main-actor HudSettings decode threw: \(error)")
  }
}
bgSettingsGroup.wait()

let dispatcherOnlySnap = HudSnapshot(
  items: [
    HudItem(uid: "d-active", number: 10, title: "APP-10 Active task", status: "in_progress", note: nil, wait: nil, question: nil, chat: nil, links: nil)
  ],
  questions: [],
  agents: [
    HudAgent(orcaSessionId: "a-blocked", paneKey: nil, title: "APP-10 lead", agent: "claude", state: "needs-input", workspace: "slot-1")
  ],
  automations: [],
  slots: [],
  maxSlots: 0
)
expect(dispatcherOnlySnap.needsYou == 0, "Blocked worker agent must not increment needsYou when Dispatcher has not escalated")
expect(dispatcherOnlySnap.inProgress == 1, "Active task count should be 1")
expect(dispatcherOnlySnap.working == 0, "Working agent count should be 0")

var escalatedSnap = dispatcherOnlySnap
escalatedSnap.items.append(
  HudItem(uid: "d-esc", number: 11, title: "APP-11 Decision needed", status: "needs_you", note: nil, wait: nil, question: nil, chat: nil, links: nil)
)
expect(escalatedSnap.needsYou == 1, "Dispatcher needs_you item should increment needsYou")

let duplicateAgents: [HudAgent] = [
  HudAgent(orcaSessionId: "s-1", paneKey: nil, title: "APP-10 lead", agent: "claude", state: "working", workspace: "slot-1", branch: "feat/app-10", stageComment: nil, lastMessage: "Checking", stateStartedAt: now),
  HudAgent(orcaSessionId: "s-1", paneKey: "p-1", title: "APP-10 lead", agent: "claude", state: "working", workspace: "slot-1", branch: "feat/app-10", stageComment: "Running tests", lastMessage: nil, stateStartedAt: now.addingTimeInterval(5)),
  HudAgent(orcaSessionId: nil, paneKey: "p-1", title: "APP-10 lead", agent: "claude", state: "working", workspace: "slot-1", branch: "feat/app-10"),
  HudAgent(orcaSessionId: nil, paneKey: nil, title: "APP-10 lead", agent: "claude", state: "working", workspace: "slot-1", branch: "feat/app-10"),
  HudAgent(orcaSessionId: "s-2", paneKey: "p-2", title: "APP-10 worker A", agent: "antigravity", state: "working", workspace: "slot-1", branch: "feat/app-10")
]
let deduped = deduplicateAgents(duplicateAgents)
expect(deduped.count == 2, "Expected duplicate lead entries to collapse while preserving parallel worker")
expect(deduped[0].stageComment == "Running tests" && deduped[0].lastMessage == "Checking", "Merged duplicate agent should retain non-nil metadata")

// 12. Decision Popup Markdown block parser + reply composer
let sampleMarkdown = """
**APP-42 — Add rate limiter middleware**
Adds throttling across API endpoints.

**Recommendation:** **Soft warn first** — observe traffic before blocking.

**Key points**
- Hook into gateway
- Emit per-key metrics

### Next step
Confirm rollout mode below.
"""
let blocks = parseMarkdownBlocks(sampleMarkdown)
expect(blocks.count == 8, "Expected 8 markdown blocks, got \(blocks.count)")
expect(blocks[0] == .heading("APP-42 — Add rate limiter middleware"), "Bold heading failed")
expect(blocks[1] == .paragraph("Adds throttling across API endpoints."), "Paragraph block failed")
expect(blocks[2] == .recommendation("**Soft warn first** — observe traffic before blocking."), "Recommendation block failed")
expect(blocks[3] == .heading("Key points"), "Section heading failed")
expect(blocks[4] == .bullet("Hook into gateway"), "First bullet failed")
expect(blocks[5] == .bullet("Emit per-key metrics"), "Second bullet failed")
expect(blocks[6] == .heading("Next step"), "Hash heading failed")
expect(blocks[7] == .paragraph("Confirm rollout mode below."), "Trailing paragraph failed")

let bgMdGroup = DispatchGroup()
bgMdGroup.enter()
DispatchQueue.global(qos: .userInitiated).async {
  defer { bgMdGroup.leave() }
  let bgBlocks = parseMarkdownBlocks(sampleMarkdown)
  expect(bgBlocks.count == blocks.count, "Off-main-actor markdown parse failed")
}
bgMdGroup.wait()

let singlePrompt = [HudItemPrompt(prompt: "Rollout?", options: [])]
expect(composeDecisionReply(prompts: singlePrompt, selections: [0: "Soft warn"], freeform: "") == "Soft warn", "Single choice reply failed")
expect(composeDecisionReply(prompts: singlePrompt, selections: [0: "Soft warn"], freeform: "Check staging logs") == "Selected: Soft warn\n\nCheck staging logs", "Single choice + note reply failed")

let twoPrompts = [
  HudItemPrompt(prompt: "Rollout?", options: []),
  HudItemPrompt(prompt: "Fallback?", options: [])
]
expect(
  composeDecisionReply(prompts: twoPrompts, selections: [0: "Soft warn", 1: "API key only"], freeform: "Ship tomorrow")
    == "- Rollout?: Soft warn\n- Fallback?: API key only\n\nNote: Ship tomorrow",
  "Multi-prompt reply failed"
)
expect(composeDecisionReply(prompts: twoPrompts, selections: [:], freeform: "Hold for now") == "Hold for now", "Freeform-only reply failed")
expect(composeDecisionReply(prompts: twoPrompts, selections: [:], freeform: "   ").isEmpty, "Empty reply must be empty")

// 13. Non-early-return bot-item question parser, flat single-question, showIdentifier, and HudAlertTone
let shadowedQuestionData = Data(#"{"ok":true,"result":{"item":{"number":42,"uid":"uid-42","status":"needs_you","question":{"text":"Choose rollout mode?"}},"events":[{"data":{"ask":{"context":"Rollout context","questions":[{"prompt":"Rollout mode?","recommended":0,"options":["Soft warn | Log first","Hard block | Return 429"]}]}}}]}}"#.utf8)
let shadowedQuestion = parseBotItemQuestion(from: shadowedQuestionData)
expect(shadowedQuestion != nil, "Shadowed question failed to parse")
expect(shadowedQuestion?.prompts.count == 1, "Prompt-less item.question must not hide event options")
expect(shadowedQuestion?.prompts[0].options.count == 2, "Expected 2 options from events fallback")
expect(shadowedQuestion?.prompts[0].options[0].label == "Soft warn", "Expected Soft warn label")
expect(shadowedQuestion?.prompts[0].options[0].detail == "Log first", "Expected Log first detail")

let flatQuestionData = Data(#"{"ok":true,"result":{"item":{"question":{"prompt":"Proceed with deploy?","recommended":1,"options":["Hold","Ship now | Deploy to staging"]}}}}"#.utf8)
let flatQuestion = parseBotItemQuestion(from: flatQuestionData)
expect(flatQuestion?.prompts.count == 1 && flatQuestion?.prompts[0].options.count == 2, "Flat single-question options failed")
expect(flatQuestion?.prompts[0].options[1].recommended == true && flatQuestion?.prompts[0].options[1].detail == "Deploy to staging", "Flat recommended option failed")

let idItem = HudItem(uid: "uid-42", number: 42, title: "APP-42 Test", status: "needs_you", note: nil, wait: nil, question: nil, chat: nil, links: nil)
expect(idItem.id == "uid-42" && idItem.showIdentifier == "42", "showIdentifier must prefer numeric number over uid")
expect(HudAlertTone.normal != HudAlertTone.attention && HudAlertTone.attention != HudAlertTone.problem, "HudAlertTone cases must be distinct")

let bgShadowGroup = DispatchGroup()
bgShadowGroup.enter()
DispatchQueue.global(qos: .userInitiated).async {
  defer { bgShadowGroup.leave() }
  let q = parseBotItemQuestion(from: shadowedQuestionData)
  expect(q?.prompts.first?.options.count == 2, "Off-main-actor shadowed question decode failed")
}
bgShadowGroup.wait()

// 14. AgentBrand matching across all 12 providers + boundary safety (on and off MainActor)
expect(AgentBrand.match("claude") == .claude, "claude brand match failed")
expect(AgentBrand.match("Claude Code") == .claude, "Claude Code brand match failed")
expect(AgentBrand.match("anthropic-agent") == .claude, "anthropic brand match failed")
expect(AgentBrand.match("antigravity") == .antigravity, "antigravity brand match failed")
expect(AgentBrand.match("AGY") == .antigravity, "AGY brand match failed")
expect(AgentBrand.match("opencode") == .opencode, "opencode brand match failed")
expect(AgentBrand.match("opencode2") == .opencode, "opencode2 brand match failed")
expect(AgentBrand.match("codex") == .codex, "codex brand match failed")
expect(AgentBrand.match("openai") == .codex, "openai brand match failed")
expect(AgentBrand.match("gpt-5") == .codex, "gpt token brand match failed")
expect(AgentBrand.match("gemini") == .gemini, "gemini brand match failed")
expect(AgentBrand.match("cursor") == .cursor, "cursor brand match failed")
expect(AgentBrand.match("github-copilot") == .copilot, "copilot brand match failed")
expect(AgentBrand.match("deepseek") == .deepseek, "deepseek brand match failed")
expect(AgentBrand.match("dsh") == .deepseek, "dsh token brand match failed")
expect(AgentBrand.match("pi") == .pi, "pi exact token match failed")
expect(AgentBrand.match("pi-agent") == .pi, "pi prefix token match failed")
expect(AgentBrand.match("aider") == .aider, "aider brand match failed")
expect(AgentBrand.match("amp") == .amp, "amp token brand match failed")
expect(AgentBrand.match("windsurf") == .windsurf, "windsurf brand match failed")
expect(AgentBrand.match("api-bot") == nil, "api-bot must not false-match pi")
expect(AgentBrand.match("example") == nil, "example must not false-match amp")
expect(AgentBrand.match("custom-bot") == nil, "Unknown agent must fall back to text badge")
expect(AgentBrand.match(nil) == nil, "Nil agent must return nil brand")

let bgBrandGroup = DispatchGroup()
bgBrandGroup.enter()
DispatchQueue.global(qos: .userInitiated).async {
  defer { bgBrandGroup.leave() }
  expect(
    AgentBrand.match("claude") == .claude
      && AgentBrand.match("antigravity") == .antigravity
      && AgentBrand.match("opencode") == .opencode
      && AgentBrand.match("codex") == .codex
      && AgentBrand.match("api-bot") == nil,
    "Off-main-actor brand match failed"
  )
}
bgBrandGroup.wait()

print("All 14 menu bar verification checks passed")
