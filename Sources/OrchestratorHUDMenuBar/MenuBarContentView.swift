import AppKit
import SwiftUI

private let footerRelativeFormatter: RelativeDateTimeFormatter = {
  let formatter = RelativeDateTimeFormatter()
  formatter.unitsStyle = .short
  return formatter
}()

struct MenuBarContentView: View {
  @ObservedObject var model: MenuBarModel
  var useScrollView = true
  var sectionMaxHeight: CGFloat? = nil
  @Environment(\.colorScheme) private var systemScheme

  private var resolvedScheme: ColorScheme {
    model.appearance.colorScheme ?? systemScheme
  }

  var body: some View {
    let palette = HudPalette(scheme: resolvedScheme)

    VStack(spacing: 13) {
      // 1. Contextual Top Hero Banner
      if let banner = heroBanner(palette: palette) {
        banner
      }

      // 2. Centered Command Constellation Header
      HStack {
        HStack(spacing: 5) {
          Circle()
            .fill(statusDotColor(palette))
            .frame(width: 6.5, height: 6.5)
          Text(model.headerStatusText)
            .font(.system(size: 11, weight: .medium))
            .foregroundStyle(palette.secondaryText)
            .lineLimit(1)
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 4)
        .background(palette.card, in: Capsule())
        .overlay(Capsule().strokeBorder(statusPillBorder(palette), lineWidth: 1))
        .frame(maxWidth: .infinity, alignment: .leading)

        HudEmblemView(dotColor: statusDotColor(palette), ringTint: emblemRingTint(palette))

        HStack(spacing: 2) {
          VorssaintHeaderIconButton(
            symbolName: "arrow.clockwise",
            help: "Refresh",
            isDisabled: model.isRefreshing,
            isSpinning: model.isRefreshing
          ) {
            Task { await model.refresh() }
          }
          VorssaintHeaderIconButton(
            symbolName: model.effectiveSourceMode == .claude ? "folder" : "arrow.up.forward.app",
            help: model.effectiveSourceMode == .claude ? "Open ~/.claude folder" : "Open in Orca"
          ) {
            model.openPrimaryTarget()
          }
        }
        .frame(maxWidth: .infinity, alignment: .trailing)
      }
      .padding(.top, 2)

      // 3. Compact Source Toggle (Orca / Claude / Both)
      if model.claudeEnabled {
        HStack(spacing: 3) {
          ForEach(HudDataSourceMode.allCases) { mode in
            SourceToggleSegment(
              label: mode.label,
              brand: mode == .claude ? .claude : nil,
              isSelected: model.sourceMode == mode
            ) {
              model.setSourceMode(mode)
            }
          }
        }
        .padding(3)
        .frame(width: 222)
        .background(palette.card, in: Capsule())
        .overlay(Capsule().strokeBorder(palette.cardBorder, lineWidth: 1))
      }

      // 4. Icon-Only Segmented Tab Bar
      HStack(spacing: 4) {
        ForEach(HudTab.allCases) { tab in
          SegmentedTabButton(
            tab: tab,
            isSelected: !model.showingSettings && model.selectedTab == tab,
            dotColor: tabIndicatorColor(for: tab, palette: palette),
            count: model.snapshot.badgeCount(for: tab)
          ) {
            model.selectTab(tab)
          }
        }
      }
      .padding(4)
      .background(palette.card, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
      .overlay(
        RoundedRectangle(cornerRadius: 12, style: .continuous)
          .strokeBorder(palette.cardBorder, lineWidth: 1)
      )

      // 5. Uppercase Tracked Section Header
      HStack {
        Text(model.showingSettings ? "SETTINGS" : model.selectedTab.sectionHeader)
          .font(.system(size: 11, weight: .semibold))
          .tracking(0.8)
          .foregroundStyle(palette.secondaryText)
        Spacer()
        if let feedback = model.actionFeedback {
          Text(feedback)
            .font(.system(size: 10.5, weight: .medium))
            .foregroundStyle(palette.accentBlue)
            .lineLimit(1)
        } else if !model.showingSettings && model.selectedTab == .slots && model.isLoadingSlots {
          Text("Loading slots…")
            .font(.system(size: 10.5))
            .foregroundStyle(palette.tertiaryText)
        } else if let lastUpdated = model.lastUpdated {
          Text(updatedLabel(for: lastUpdated))
            .font(.system(size: 10.5))
            .foregroundStyle(palette.tertiaryText)
        }
      }
      .padding(.horizontal, 2)

      // 6. Active Section Card (Expanded height)
      Group {
        if useScrollView {
          ScrollView(.vertical, showsIndicators: true) {
            activeSectionContent
              .padding(.bottom, 2)
          }
          .frame(minHeight: 380, maxHeight: 580)
        } else if let sectionMaxHeight {
          activeSectionContent
            .padding(.bottom, 2)
            .frame(maxHeight: sectionMaxHeight, alignment: .top)
            .clipped()
            .overlay(alignment: .bottom) {
              LinearGradient(
                colors: [Color.clear, palette.canvas.opacity(0.92)],
                startPoint: .top,
                endPoint: .bottom
              )
              .frame(height: 24)
              .allowsHitTesting(false)
            }
            .overlay(alignment: .topTrailing) {
              Capsule()
                .fill(Color.white.opacity(palette.isDark ? 0.22 : 0.24))
                .frame(width: 4.5, height: 110)
                .padding(.top, 10)
                .padding(.trailing, -8)
                .allowsHitTesting(false)
            }
        } else {
          activeSectionContent
            .padding(.bottom, 2)
        }
      }

      // 7. Bottom 2-Button Footer
      HStack(spacing: 10) {
        VorssaintFooterButton(
          title: "Settings",
          symbolName: "gearshape",
          isActive: model.showingSettings
        ) {
          model.toggleSettings()
        }
        VorssaintFooterButton(
          title: "Quit",
          symbolName: "power"
        ) {
          model.stop()
          NSApplication.shared.terminate(nil)
        }
      }
    }
    .padding(16)
    .frame(width: 460)
    .background(alignment: .top) {
      ZStack(alignment: .top) {
        palette.canvas
        if let glowColor = ambientGlowColor(palette) {
          RadialGradient(
            colors: [glowColor, Color.clear],
            center: .top,
            startRadius: 12,
            endRadius: 230
          )
          .frame(height: 220)
          .allowsHitTesting(false)
        }
      }
    }
    .animation(.easeOut(duration: 0.22), value: model.alertTone)
    .preferredColorScheme(model.appearance.colorScheme)
  }

  @ViewBuilder
  private var activeSectionContent: some View {
    if model.showingSettings {
      SettingsCardView(model: model)
    } else {
      switch model.selectedTab {
      case .tasks:
        TasksCardView(model: model)
      case .agents:
        AgentsCardView(model: model)
      case .watchers:
        AutomationsCardView(automations: model.snapshot.watchers, isWatcher: true, sourceMode: model.effectiveSourceMode)
      case .schedules:
        AutomationsCardView(automations: model.snapshot.schedules, isWatcher: false, sourceMode: model.effectiveSourceMode)
      case .slots:
        SlotsCardView(model: model)
      }
    }
  }

  private func updatedLabel(for date: Date) -> String {
    let elapsed = Date().timeIntervalSince(date)
    if abs(elapsed) < 5 {
      return "Updated just now"
    }
    return "Updated \(footerRelativeFormatter.localizedString(for: date, relativeTo: Date()))"
  }

  private func heroBanner(palette: HudPalette) -> VorssaintBanner? {
    let s = model.snapshot
    if s.stalled > 0 || s.needsYou > 0 {
      let title: String
      if s.stalled > 0 && s.needsYou > 0 {
        title = "\(s.stalled) stalled · \(s.needsYou) waiting"
      } else if s.stalled > 0 {
        title = "\(s.stalled) \(s.stalled == 1 ? "task" : "tasks") stalled"
      } else {
        title = "\(s.needsYou) \(s.needsYou == 1 ? "decision" : "decisions") waiting"
      }
      let first = s.firstAttentionItem
      let subtitle = first?.title ?? s.unlinkedQuestions.first?.displaySubject ?? "Input needed"
      let canOpenSingleDecision = s.stalled == 0 && s.needsYou == 1 && first != nil

      return VorssaintBanner(
        title: title,
        subtitle: subtitle,
        symbolName: s.stalled > 0 ? "exclamationmark.triangle.fill" : "bell.badge.fill",
        buttonTitle: canOpenSingleDecision ? "Open" : "Review",
        background: s.stalled > 0 ? palette.dangerBanner : palette.warningBanner
      ) {
        if canOpenSingleDecision, let item = first {
          model.openDecisionPopup(for: item)
        } else {
          model.reviewAttention()
        }
      }
    }

    if let error = model.errorMessage {
      return VorssaintBanner(
        title: model.effectiveSourceMode == .orca ? "Could not reach Orca" : "Refresh error",
        subtitle: error,
        symbolName: "wifi.exclamationmark",
        buttonTitle: "Retry",
        background: palette.dangerBanner
      ) {
        Task { await model.refresh() }
      }
    }

    return nil
  }

  private func statusDotColor(_ palette: HudPalette) -> Color {
    switch model.alertTone {
    case .problem: palette.danger
    case .attention: palette.warning
    case .normal: model.snapshot.working > 0 ? palette.success : palette.secondaryText
    }
  }

  private func statusPillBorder(_ palette: HudPalette) -> Color {
    switch model.alertTone {
    case .problem: palette.danger.opacity(0.45)
    case .attention: palette.warning.opacity(0.45)
    case .normal: palette.cardBorder
    }
  }

  private func emblemRingTint(_ palette: HudPalette) -> Color? {
    switch model.alertTone {
    case .problem: palette.danger
    case .attention: palette.warning
    case .normal: nil
    }
  }

  private func ambientGlowColor(_ palette: HudPalette) -> Color? {
    switch model.alertTone {
    case .problem: palette.danger.opacity(palette.isDark ? 0.16 : 0.11)
    case .attention: palette.warning.opacity(palette.isDark ? 0.13 : 0.09)
    case .normal: nil
    }
  }

  private func tabIndicatorColor(for tab: HudTab, palette: HudPalette) -> Color? {
    switch tab {
    case .tasks:
      if model.snapshot.stalled > 0 { return palette.danger }
      if model.snapshot.needsYou > 0 { return palette.warning }
      return nil
    case .agents:
      return model.snapshot.working > 0 ? palette.success : nil
    case .watchers:
      return nil
    case .schedules:
      return nil
    case .slots:
      return model.snapshot.slotsError != nil ? palette.warning : nil
    }
  }
}

private struct SourceToggleSegment: View {
  @Environment(\.colorScheme) private var colorScheme
  @StateObject private var hoverState = LocalBoolState()

  let label: String
  var brand: AgentBrand? = nil
  let isSelected: Bool
  let action: () -> Void

  var body: some View {
    let palette = HudPalette(scheme: colorScheme)
    Button(action: action) {
      HStack(spacing: 4) {
        if let brand {
          AgentBrandIcon(
            brand: brand,
            size: 11,
            monochromeColor: isSelected ? .white : nil
          )
        }
        Text(label)
          .font(.system(size: 11, weight: isSelected ? .semibold : .medium))
      }
      .foregroundStyle(isSelected ? .white : (hoverState.value ? palette.primaryText : palette.secondaryText))
        .frame(maxWidth: .infinity)
        .frame(height: 22)
        .background(
          Capsule().fill(isSelected ? palette.accentBlue : (hoverState.value ? palette.chip.opacity(0.6) : Color.clear))
        )
    }
    .buttonStyle(PressScaleButtonStyle())
    .onHover { hoverState.value = $0 }
  }
}

private struct SegmentedTabButton: View {
  @Environment(\.colorScheme) private var colorScheme
  @StateObject private var hoverState = LocalBoolState()

  let tab: HudTab
  let isSelected: Bool
  let dotColor: Color?
  let count: Int
  let action: () -> Void

  var body: some View {
    let palette = HudPalette(scheme: colorScheme)
    Button(action: action) {
      ZStack(alignment: .topTrailing) {
        Image(systemName: tab.symbolName)
          .font(.system(size: 14, weight: isSelected ? .semibold : .medium))
          .foregroundStyle(isSelected ? palette.activeTabIcon : (hoverState.value ? palette.primaryText : palette.inactiveTabIcon))
          .frame(maxWidth: .infinity)
          .frame(height: 32)
          .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
              .fill(isSelected ? palette.activeTabTint : (hoverState.value ? palette.chip.opacity(0.6) : Color.clear))
          )

        if let dotColor {
          Circle()
            .fill(dotColor)
            .frame(width: 5.5, height: 5.5)
            .offset(x: -14, y: 5)
        }
      }
      .contentShape(Rectangle())
    }
    .buttonStyle(PressScaleButtonStyle())
    .onHover { hoverState.value = $0 }
    .help("\(tab.title) (\(count))")
    .accessibilityLabel("\(tab.title), \(count)")
  }
}
