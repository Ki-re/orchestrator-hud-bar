import AppKit
import SwiftUI

@main
enum OrchestratorHUDEntryPoint {
  static func main() {
    let args = CommandLine.arguments
    if let iconIndex = args.firstIndex(of: "--render-menubar-icon"), iconIndex + 1 < args.count {
      renderMenuBarIconPreview(to: args[iconIndex + 1])
      return
    }
    if let brandsIndex = args.firstIndex(of: "--render-brands"), brandsIndex + 1 < args.count {
      renderBrandsPreview(to: args[brandsIndex + 1])
      return
    }
    if let decisionIndex = args.firstIndex(of: "--render-decision-preview"), decisionIndex + 1 < args.count {
      renderDecisionPreview(to: args[decisionIndex + 1])
      return
    }
    if let desktopIndex = args.firstIndex(of: "--render-desktop-preview"), desktopIndex + 1 < args.count {
      let outputPath = args[desktopIndex + 1]
      var tabName = "agents"
      if let tabIndex = args.firstIndex(of: "--tab"), tabIndex + 1 < args.count {
        tabName = args[tabIndex + 1].lowercased()
      }
      var sourceMode: HudDataSourceMode = .orca
      if let sourceIndex = args.firstIndex(of: "--source"), sourceIndex + 1 < args.count,
         let parsed = HudDataSourceMode(rawValue: args[sourceIndex + 1].lowercased()) {
        sourceMode = parsed
      }
      renderDesktopPreview(to: outputPath, tabName: tabName, sourceMode: sourceMode)
      return
    }
    if let previewIndex = args.firstIndex(of: "--render-preview"), previewIndex + 1 < args.count {
      let outputPath = args[previewIndex + 1]
      var tabName = "tasks"
      if let tabIndex = args.firstIndex(of: "--tab"), tabIndex + 1 < args.count {
        tabName = args[tabIndex + 1].lowercased()
      }
      var sourceMode: HudDataSourceMode = .orca
      if let sourceIndex = args.firstIndex(of: "--source"), sourceIndex + 1 < args.count,
         let parsed = HudDataSourceMode(rawValue: args[sourceIndex + 1].lowercased()) {
        sourceMode = parsed
      }
      renderPreview(to: outputPath, tabName: tabName, sourceMode: sourceMode)
      return
    }
    OrchestratorHUDMenuBarApp.main()
  }

  private static func renderMenuBarIconPreview(to outputPath: String) {
    let app = NSApplication.shared
    app.setActivationPolicy(.prohibited)

    let view = HStack(spacing: 18) {
      HStack(spacing: 4) {
        Image(nsImage: HudBranding.menuBarIcon)
          .foregroundStyle(Color.white)
        Text("—")
          .font(.system(size: 13, weight: .medium).monospacedDigit())
          .foregroundStyle(Color.white)
      }
      Image(nsImage: HudBranding.menuBarCompositeImage(tone: .attention, badgeText: "1!"))
      Image(nsImage: HudBranding.menuBarCompositeImage(tone: .problem, badgeText: "2!"))
    }
    .padding(.horizontal, 14)
    .padding(.vertical, 9)
    .background(Color(red: 0.118, green: 0.118, blue: 0.130))
    .environment(\.colorScheme, .dark)

    let renderer = ImageRenderer(content: view)
    renderer.scale = 4.0
    guard let cgImage = renderer.cgImage,
          let png = NSBitmapImageRep(cgImage: cgImage).representation(using: .png, properties: [:]) else {
      fputs("Failed to render menu bar icon preview\n", stderr)
      Foundation.exit(1)
    }
    do {
      try png.write(to: URL(fileURLWithPath: outputPath), options: .atomic)
      Foundation.exit(0)
    } catch {
      fputs("Failed to write menu bar icon preview: \(error.localizedDescription)\n", stderr)
      Foundation.exit(1)
    }
  }

  private static func renderBrandsPreview(to outputPath: String) {
    let app = NSApplication.shared
    app.setActivationPolicy(.prohibited)

    let cols = Array(repeating: GridItem(.fixed(112), spacing: 12), count: 4)
    let view = LazyVGrid(columns: cols, spacing: 14) {
      ForEach(AgentBrand.allCases, id: \.self) { brand in
        HStack(spacing: 8) {
          AgentLogoBadge(provider: brand.rawValue, isEnabled: true, size: 13.5)
          Text(brand.displayName)
            .font(.system(size: 11.5, weight: .medium))
            .foregroundStyle(Color.white.opacity(0.9))
            .lineLimit(1)
          Spacer(minLength: 0)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .background(Color(red: 0.13, green: 0.13, blue: 0.15), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
      }
    }
    .padding(18)
    .background(Color(red: 0.082, green: 0.082, blue: 0.090))
    .environment(\.colorScheme, .dark)

    let renderer = ImageRenderer(content: view)
    renderer.scale = 2.0
    guard let cgImage = renderer.cgImage,
          let pngData = NSBitmapImageRep(cgImage: cgImage).representation(using: .png, properties: [:]) else {
      fputs("Failed to render brands preview\n", stderr)
      Foundation.exit(1)
    }
    do {
      try pngData.write(to: URL(fileURLWithPath: outputPath), options: .atomic)
      Foundation.exit(0)
    } catch {
      fputs("Failed to write brands preview: \(error.localizedDescription)\n", stderr)
      Foundation.exit(1)
    }
  }

  private static func renderDecisionPreview(to outputPath: String) {
    let app = NSApplication.shared
    app.setActivationPolicy(.prohibited)

    let model = MenuBarModel(demoMode: true, initialSourceMode: .orca)
    let demoItem = HudSnapshot.demo.items[0]
    let draft = DecisionDraftState(item: demoItem, initialSelections: [0: "Soft warn first"])
    let view = DecisionPopupView(
      model: model,
      draft: draft,
      useScrollView: false,
      useVibrancy: false,
      showTrafficLightStrip: true,
      showSimulatedTrafficLights: true,
      animateOnAppear: false,
      onClose: {}
    )
    .frame(width: 580)
    .padding(18)
    .background(Color(red: 0.055, green: 0.055, blue: 0.065))
    .environment(\.colorScheme, .dark)

    let renderer = ImageRenderer(content: view)
    renderer.scale = 2.0
    guard let cgImage = renderer.cgImage,
          let pngData = NSBitmapImageRep(cgImage: cgImage).representation(using: .png, properties: [:]) else {
      fputs("Failed to render decision preview image\n", stderr)
      Foundation.exit(1)
    }

    let outputURL = URL(fileURLWithPath: outputPath)
    do {
      try FileManager.default.createDirectory(
        at: outputURL.deletingLastPathComponent(),
        withIntermediateDirectories: true
      )
      try pngData.write(to: outputURL, options: .atomic)
      Foundation.exit(0)
    } catch {
      fputs("Failed to write decision preview PNG: \(error.localizedDescription)\n", stderr)
      Foundation.exit(1)
    }
  }

  private static func renderPreview(to outputPath: String, tabName: String, sourceMode: HudDataSourceMode) {
    let app = NSApplication.shared
    app.setActivationPolicy(.prohibited)

    let model = MenuBarModel(demoMode: true, initialSourceMode: sourceMode)
    switch tabName {
    case "agents": model.selectTab(.agents)
    case "watchers": model.selectTab(.watchers)
    case "schedules": model.selectTab(.schedules)
    case "slots": model.selectTab(.slots)
    case "settings": model.showingSettings = true
    default: model.selectTab(.tasks)
    }

    let view = MenuBarContentView(model: model, useScrollView: false)
      .environment(\.colorScheme, model.appearance.colorScheme ?? .dark)
    let renderer = ImageRenderer(content: view)
    renderer.scale = 2.0

    guard let cgImage = renderer.cgImage else {
      fputs("Failed to render preview image\n", stderr)
      Foundation.exit(1)
    }

    let bitmap = NSBitmapImageRep(cgImage: cgImage)
    guard let pngData = bitmap.representation(using: .png, properties: [:]) else {
      fputs("Failed to encode PNG preview\n", stderr)
      Foundation.exit(1)
    }

    let outputURL = URL(fileURLWithPath: outputPath)
    do {
      try FileManager.default.createDirectory(
        at: outputURL.deletingLastPathComponent(),
        withIntermediateDirectories: true
      )
      try pngData.write(to: outputURL, options: .atomic)
      Foundation.exit(0)
    } catch {
      fputs("Failed to write preview PNG: \(error.localizedDescription)\n", stderr)
      Foundation.exit(1)
    }
  }
}

struct OrchestratorHUDMenuBarApp: App {
  @StateObject private var model: MenuBarModel

  init() {
    let args = CommandLine.arguments
    let isDemo = args.contains("--demo")
    var initialSource: HudDataSourceMode?
    if let sourceIndex = args.firstIndex(of: "--source"), sourceIndex + 1 < args.count {
      initialSource = HudDataSourceMode(rawValue: args[sourceIndex + 1].lowercased())
    }
    let model = MenuBarModel(demoMode: isDemo, initialSourceMode: initialSource)
    model.start()
    _model = StateObject(wrappedValue: model)
  }

  var body: some Scene {
    MenuBarExtra {
      MenuBarContentView(model: model)
    } label: {
      Group {
        if model.alertTone == .normal {
          HStack(spacing: 4) {
            Image(nsImage: HudBranding.menuBarIcon)
            Text(model.badgeText)
              .monospacedDigit()
          }
        } else {
          Image(nsImage: HudBranding.menuBarCompositeImage(tone: model.alertTone, badgeText: model.badgeText))
        }
      }
    }
    .menuBarExtraStyle(.window)
  }
}
