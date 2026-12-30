import AppKit
import SwiftUI

func renderDesktopPreview(to outputPath: String, tabName: String = "agents", sourceMode: HudDataSourceMode = .orca) {
  let app = NSApplication.shared
  app.setActivationPolicy(.prohibited)

  let popoverModel = MenuBarModel(demoMode: true, initialSourceMode: sourceMode)
  let sectionMaxHeight: CGFloat?
  switch tabName {
  case "tasks":
    popoverModel.selectTab(.tasks)
    sectionMaxHeight = 455
  case "watchers":
    popoverModel.selectTab(.watchers)
    sectionMaxHeight = nil
  case "schedules":
    popoverModel.selectTab(.schedules)
    sectionMaxHeight = nil
  case "slots":
    popoverModel.selectTab(.slots)
    sectionMaxHeight = nil
  case "settings":
    popoverModel.showingSettings = true
    sectionMaxHeight = 455
  default:
    popoverModel.selectTab(.agents)
    sectionMaxHeight = nil
  }

  let popupModel = MenuBarModel(demoMode: true, initialSourceMode: sourceMode)
  let demoItem = HudSnapshot.demo.items[0]
  let draft = DecisionDraftState(item: demoItem, initialSelections: [0: "Soft warn first"])

  let view = MockMacDesktopPreviewView(
    popoverModel: popoverModel,
    popupModel: popupModel,
    decisionDraft: draft,
    sectionMaxHeight: sectionMaxHeight
  )
  .environment(\.colorScheme, .dark)

  let renderer = ImageRenderer(content: view)
  renderer.scale = 2.0
  renderer.proposedSize = ProposedViewSize(width: 1440, height: 900)

  guard let cgImage = renderer.cgImage,
        let pngData = NSBitmapImageRep(cgImage: cgImage).representation(using: .png, properties: [:]) else {
    fputs("Failed to render desktop preview PNG\n", stderr)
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
    fputs("Failed to write desktop preview PNG: \(error.localizedDescription)\n", stderr)
    Foundation.exit(1)
  }
}

struct MockMacDesktopPreviewView: View {
  @ObservedObject var popoverModel: MenuBarModel
  @ObservedObject var popupModel: MenuBarModel
  @ObservedObject var decisionDraft: DecisionDraftState
  var sectionMaxHeight: CGFloat? = nil

  private let canvasWidth: CGFloat = 1440
  private let canvasHeight: CGFloat = 900

  var body: some View {
    ZStack(alignment: .topLeading) {
      // 1. macOS Sequoia-inspired dark abstract wallpaper
      SequoiaDarkWallpaper()

      // 2. Recessed background code / terminal window
      MockCodeEditorWindow()
        .frame(width: 640, height: 520)
        .offset(x: 46, y: 64)

      // 3. Real floating Decision Popup window
      DecisionPopupView(
        model: popupModel,
        draft: decisionDraft,
        useScrollView: false,
        useVibrancy: false,
        showTrafficLightStrip: true,
        showSimulatedTrafficLights: true,
        animateOnAppear: false,
        fixedWidth: 564,
        bodyMaxHeight: 452,
        onClose: {}
      )
      .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
      .shadow(color: Color.black.opacity(0.55), radius: 30, x: 0, y: 16)
      .shadow(color: Color.black.opacity(0.28), radius: 6, x: 0, y: 2)
      .offset(x: 326, y: 148)

      // 4. Real Menu Bar popover dropping beneath the highlighted status item
      MenuBarContentView(
        model: popoverModel,
        useScrollView: false,
        sectionMaxHeight: sectionMaxHeight
      )
      .environment(\.colorScheme, .dark)
      .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
      .overlay(
        RoundedRectangle(cornerRadius: 16, style: .continuous)
          .strokeBorder(
            LinearGradient(
              colors: [
                Color.white.opacity(0.18),
                Color.white.opacity(0.08)
              ],
              startPoint: .top,
              endPoint: .bottom
            ),
            lineWidth: 1
          )
      )
      .shadow(color: Color.black.opacity(0.58), radius: 28, x: 0, y: 14)
      .shadow(color: Color.black.opacity(0.26), radius: 5, x: 0, y: 2)
      .offset(x: 950, y: 37)

      // 5. Authentic macOS top menu bar ("taskbar")
      MockMacMenuBar()
        .frame(width: canvasWidth, height: 30)

      // 6. Floating macOS Dock (bottom center)
      MockMacDock()
        .frame(width: canvasWidth, alignment: .center)
        .offset(y: 828)
    }
    .frame(width: canvasWidth, height: canvasHeight, alignment: .topLeading)
    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    .overlay(
      RoundedRectangle(cornerRadius: 14, style: .continuous)
        .strokeBorder(Color.white.opacity(0.10), lineWidth: 1)
    )
  }
}

// MARK: - 1. Sequoia-inspired dark abstract wallpaper

private struct SequoiaDarkWallpaper: View {
  var body: some View {
    ZStack {
      LinearGradient(
        colors: [
          Color(red: 0.027, green: 0.043, blue: 0.086), // #070B16
          Color(red: 0.051, green: 0.086, blue: 0.169), // #0D162B
          Color(red: 0.035, green: 0.051, blue: 0.102)  // #090D1A
        ],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
      )

      // Sapphire ribbon
      Ellipse()
        .fill(
          LinearGradient(
            colors: [
              Color(red: 0.114, green: 0.306, blue: 0.847).opacity(0.36), // #1D4ED8
              Color(red: 0.114, green: 0.306, blue: 0.847).opacity(0.05)
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
          )
        )
        .frame(width: 1180, height: 420)
        .rotationEffect(.degrees(-16))
        .offset(x: -180, y: 120)
        .blur(radius: 95)

      // Indigo-violet crest
      Ellipse()
        .fill(
          LinearGradient(
            colors: [
              Color(red: 0.263, green: 0.220, blue: 0.792).opacity(0.28), // #4338CA
              Color(red: 0.192, green: 0.145, blue: 0.620).opacity(0.06)
            ],
            startPoint: .leading,
            endPoint: .trailing
          )
        )
        .frame(width: 980, height: 500)
        .rotationEffect(.degrees(18))
        .offset(x: 280, y: -150)
        .blur(radius: 110)

      // Ocean teal-cyan lower silk sweep
      Ellipse()
        .fill(
          LinearGradient(
            colors: [
              Color(red: 0.055, green: 0.455, blue: 0.565).opacity(0.30), // #0E7490
              Color(red: 0.055, green: 0.455, blue: 0.565).opacity(0.04)
            ],
            startPoint: .bottomLeading,
            endPoint: .topTrailing
          )
        )
        .frame(width: 1050, height: 390)
        .rotationEffect(.degrees(-11))
        .offset(x: 150, y: 290)
        .blur(radius: 95)

      // Subtle warm twilight amber-terracotta horizon accent echoing the amber HUD state
      Ellipse()
        .fill(Color(red: 0.761, green: 0.255, blue: 0.047).opacity(0.15)) // #C2410C
        .frame(width: 680, height: 290)
        .rotationEffect(.degrees(-8))
        .offset(x: 420, y: -110)
        .blur(radius: 100)

      // Delicate luminous silk wave contours
      Canvas { context, size in
        let waveA = Path { p in
          p.move(to: CGPoint(x: -60, y: size.height * 0.68))
          p.addCurve(
            to: CGPoint(x: size.width + 60, y: size.height * 0.28),
            control1: CGPoint(x: size.width * 0.28, y: size.height * 0.24),
            control2: CGPoint(x: size.width * 0.66, y: size.height * 0.76)
          )
        }
        context.stroke(waveA, with: .color(Color.white.opacity(0.06)), lineWidth: 52)

        let waveB = Path { p in
          p.move(to: CGPoint(x: -60, y: size.height * 0.86))
          p.addCurve(
            to: CGPoint(x: size.width + 60, y: size.height * 0.52),
            control1: CGPoint(x: size.width * 0.34, y: size.height * 0.54),
            control2: CGPoint(x: size.width * 0.72, y: size.height * 0.90)
          )
        }
        context.stroke(waveB, with: .color(Color(red: 0.56, green: 0.78, blue: 1.0).opacity(0.055)), lineWidth: 38)
      }
      .blur(radius: 18)

      // Gentle edge vignette
      RadialGradient(
        colors: [
          Color.clear,
          Color.black.opacity(0.36)
        ],
        center: .center,
        startRadius: 340,
        endRadius: 960
      )
    }
    .frame(width: 1440, height: 900)
    .clipped()
  }
}

// MARK: - 2. Recessed mock code editor & terminal window

private struct MockCodeEditorWindow: View {
  private let codeLines: [(num: String, segments: [(text: String, color: Color)])] = {
    let kw = Color(red: 0.73, green: 0.52, blue: 0.96).opacity(0.82)
    let ty = Color(red: 0.42, green: 0.76, blue: 0.95).opacity(0.80)
    let fn = Color(red: 0.48, green: 0.70, blue: 0.98).opacity(0.80)
    let num = Color(red: 0.86, green: 0.68, blue: 0.44).opacity(0.76)
    let str = Color(red: 0.54, green: 0.80, blue: 0.56).opacity(0.76)
    let plain = Color.white.opacity(0.62)
    let dim = Color.white.opacity(0.34)
    return [
      ("1", [("import ", kw), ("{ RateLimiter } ", plain), ("from ", kw), ("'./types'", str), (";", dim)]),
      ("2", []),
      ("3", [("export class ", kw), ("TokenBucketLimiter ", ty), ("implements ", kw), ("RateLimiter ", ty), ("{", dim)]),
      ("4", [("  private ", kw), ("tokens", plain), (": ", dim), ("number", ty), (";", dim)]),
      ("5", [("  private ", kw), ("lastRefill", plain), (": ", dim), ("number", ty), (";", dim)]),
      ("6", []),
      ("7", [("  constructor(", fn), ("private readonly ", kw), ("capacity = ", plain), ("120", num), (",", dim)]),
      ("8", [("              ", plain), ("private readonly ", kw), ("refillPerSec = ", plain), ("20", num), (") {", dim)]),
      ("9", [("    this", kw), (".tokens = capacity;", plain)]),
      ("10", [("    this", kw), (".lastRefill = Date.now();", plain)]),
      ("11", [("  }", dim)]),
      ("12", []),
      ("13", [("  async ", kw), ("checkLimit(", fn), ("apiKey: ", plain), ("string", ty), (") {", dim)]),
      ("14", [("    this", kw), (".refill();", plain)]),
      ("15", [("    // APP-42: soft-warn rollout logs bursts first", dim)]),
      ("16", [("    if ", kw), ("(this", plain), (".tokens < ", plain), ("1", num), (") ", plain), ("return ", kw), ("false", num), (";", dim)]),
      ("17", [("    this", kw), (".tokens -= ", plain), ("1", num), (";", dim)]),
      ("18", [("    return ", kw), ("true", num), (";", dim)]),
      ("19", [("  }", dim)]),
      ("20", [("}", dim)])
    ]
  }()

  var body: some View {
    VStack(spacing: 0) {
      // Titlebar & tabs
      HStack(spacing: 12) {
        HStack(spacing: 7) {
          Circle().fill(Color.white.opacity(0.16)).frame(width: 11, height: 11)
          Circle().fill(Color.white.opacity(0.16)).frame(width: 11, height: 11)
          Circle().fill(Color.white.opacity(0.16)).frame(width: 11, height: 11)
        }
        .padding(.leading, 14)

        HStack(spacing: 6) {
          Text("rateLimiter.ts")
            .font(.system(size: 11, weight: .medium, design: .monospaced))
            .foregroundStyle(Color.white.opacity(0.68))
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(Color.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 6, style: .continuous))

          Text("limiter.test.ts")
            .font(.system(size: 11, weight: .regular, design: .monospaced))
            .foregroundStyle(Color.white.opacity(0.34))
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
        }

        Spacer()

        HStack(spacing: 4) {
          Image(systemName: "arrow.triangle.branch")
            .font(.system(size: 9.5, weight: .semibold))
          Text("feat/rate-limiter")
            .font(.system(size: 10.5, weight: .medium, design: .monospaced))
        }
        .foregroundStyle(Color(red: 0.56, green: 0.74, blue: 0.98).opacity(0.72))
        .padding(.horizontal, 8)
        .padding(.vertical, 3.5)
        .background(Color(red: 0.18, green: 0.42, blue: 0.85).opacity(0.16), in: Capsule())
        .padding(.trailing, 12)
      }
      .frame(height: 34)
      .background(Color.white.opacity(0.025))
      .overlay(alignment: .bottom) {
        Rectangle().fill(Color.white.opacity(0.06)).frame(height: 1)
      }

      // Code buffer
      VStack(alignment: .leading, spacing: 4) {
        ForEach(Array(codeLines.enumerated()), id: \.offset) { _, line in
          HStack(spacing: 0) {
            Text(line.num)
              .font(.system(size: 10.5, design: .monospaced))
              .foregroundStyle(Color.white.opacity(0.20))
              .frame(width: 28, alignment: .trailing)
              .padding(.trailing, 14)

            line.segments.reduce(Text("")) { partial, seg in
              partial + Text(seg.text).foregroundColor(seg.color)
            }
            .font(.system(size: 11.2, design: .monospaced))
            .lineLimit(1)

            Spacer(minLength: 0)
          }
        }
      }
      .padding(.vertical, 14)
      .padding(.horizontal, 8)
      .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)

      // Compact bottom terminal strip
      VStack(alignment: .leading, spacing: 6) {
        HStack(spacing: 14) {
          Text("TERMINAL")
            .font(.system(size: 9.5, weight: .semibold))
            .tracking(0.6)
            .foregroundStyle(Color.white.opacity(0.54))
          Text("OUTPUT")
            .font(.system(size: 9.5, weight: .medium))
            .tracking(0.6)
            .foregroundStyle(Color.white.opacity(0.28))
          Spacer()
        }
        HStack(spacing: 6) {
          Text("PASS")
            .font(.system(size: 10, weight: .bold, design: .monospaced))
            .foregroundStyle(Color(red: 0.13, green: 0.77, blue: 0.37).opacity(0.85))
            .padding(.horizontal, 5)
            .padding(.vertical, 1.5)
            .background(Color(red: 0.13, green: 0.77, blue: 0.37).opacity(0.14), in: RoundedRectangle(cornerRadius: 3.5))
          Text("src/limiter.test.ts")
            .font(.system(size: 10.5, design: .monospaced))
            .foregroundStyle(Color.white.opacity(0.58))
        }
        Text("Tests: 14 passed, 14 total  (1.42s)")
          .font(.system(size: 10.5, design: .monospaced))
          .foregroundStyle(Color.white.opacity(0.40))
      }
      .padding(.horizontal, 16)
      .padding(.vertical, 12)
      .frame(maxWidth: .infinity, alignment: .leading)
      .background(Color.black.opacity(0.26))
      .overlay(alignment: .top) {
        Rectangle().fill(Color.white.opacity(0.06)).frame(height: 1)
      }
    }
    .background(Color(red: 0.065, green: 0.072, blue: 0.102).opacity(0.92))
    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    .overlay(
      RoundedRectangle(cornerRadius: 12, style: .continuous)
        .strokeBorder(Color.white.opacity(0.09), lineWidth: 1)
    )
    .shadow(color: Color.black.opacity(0.42), radius: 24, x: 0, y: 12)
  }
}

// MARK: - 5. Authentic macOS top menu bar ("taskbar")

private struct MockMacMenuBar: View {
  var body: some View {
    HStack(spacing: 0) {
      // Left app menu items
      HStack(spacing: 16) {
        Text("\u{F8FF}")
          .font(.system(size: 14.5, weight: .semibold))
          .foregroundStyle(Color.white.opacity(0.94))
          .offset(y: -0.5)

        Text("Orca")
          .font(.system(size: 13, weight: .bold))
          .foregroundStyle(Color.white.opacity(0.95))

        ForEach(["File", "Edit", "View", "Workspaces", "Window", "Help"], id: \.self) { label in
          Text(label)
            .font(.system(size: 12.8, weight: .medium))
            .foregroundStyle(Color.white.opacity(0.84))
        }
      }
      .padding(.leading, 16)

      Spacer(minLength: 0)

      // Right system status cluster + highlighted Orchestrator HUD Bar item
      HStack(spacing: 12) {
        // Highlighted active menu bar item centered cleanly above the popover (x = 950..1410, center = 1180)
        Image(nsImage: HudBranding.menuBarCompositeImage(tone: .attention, badgeText: "1!"))
          .padding(.horizontal, 7)
          .padding(.vertical, 3)
          .background(
            RoundedRectangle(cornerRadius: 4.5, style: .continuous)
              .fill(Color.white.opacity(0.18))
          )
          .overlay(
            RoundedRectangle(cornerRadius: 4.5, style: .continuous)
              .strokeBorder(Color.white.opacity(0.14), lineWidth: 0.5)
          )

        Image(systemName: "wifi")
          .font(.system(size: 12.5, weight: .medium))
          .foregroundStyle(Color.white.opacity(0.90))

        Image(systemName: "magnifyingglass")
          .font(.system(size: 12, weight: .medium))
          .foregroundStyle(Color.white.opacity(0.90))

        Image(systemName: "switch.2")
          .font(.system(size: 12, weight: .medium))
          .foregroundStyle(Color.white.opacity(0.90))

        Image(systemName: "battery.100")
          .font(.system(size: 13.5, weight: .regular))
          .foregroundStyle(Color.white.opacity(0.90))

        Text("Tue Dec 30  10:42")
          .font(.system(size: 12.6, weight: .medium).monospacedDigit())
          .foregroundStyle(Color.white.opacity(0.92))
      }
      .padding(.trailing, 16)
    }
    .frame(height: 30)
    .background(Color(red: 0.08, green: 0.09, blue: 0.13).opacity(0.78))
    .overlay(alignment: .bottom) {
      Rectangle()
        .fill(Color.white.opacity(0.11))
        .frame(height: 1)
    }
  }
}

// MARK: - 6. Floating macOS Dock

private struct MockMacDock: View {
  var body: some View {
    HStack(spacing: 11) {
      dockTile(running: true) { FinderDockIcon() }
      dockTile(running: false) { BrowserDockIcon() }
      dockTile(running: true) { TerminalDockIcon() }
      dockTile(running: true) { CodeEditorDockIcon() }
      dockTile(running: true) { OrcaDockIcon() }
      dockTile(running: false) { NotesDockIcon() }
      dockTile(running: false) { SettingsDockIcon() }

      Rectangle()
        .fill(Color.white.opacity(0.22))
        .frame(width: 1, height: 34)
        .padding(.horizontal, 1)
        .offset(y: -2)

      dockTile(running: false) { TrashDockIcon() }
    }
    .padding(.horizontal, 13)
    .padding(.top, 8)
    .padding(.bottom, 5)
    .frame(height: 56)
    .background(
      RoundedRectangle(cornerRadius: 17, style: .continuous)
        .fill(Color(red: 0.14, green: 0.15, blue: 0.21).opacity(0.58))
    )
    .overlay(
      RoundedRectangle(cornerRadius: 17, style: .continuous)
        .strokeBorder(
          LinearGradient(
            colors: [
              Color.white.opacity(0.20),
              Color.white.opacity(0.08)
            ],
            startPoint: .top,
            endPoint: .bottom
          ),
          lineWidth: 1
        )
    )
    .shadow(color: Color.black.opacity(0.45), radius: 20, x: 0, y: 10)
  }

  private func dockTile<Content: View>(running: Bool, @ViewBuilder icon: () -> Content) -> some View {
    VStack(spacing: 3) {
      icon()
        .frame(width: 38, height: 38)
        .shadow(color: Color.black.opacity(0.32), radius: 4, x: 0, y: 2)
      Circle()
        .fill(Color.white.opacity(running ? 0.85 : 0.0))
        .frame(width: 3.5, height: 3.5)
    }
  }
}

private struct FinderDockIcon: View {
  var body: some View {
    ZStack {
      RoundedRectangle(cornerRadius: 9.5, style: .continuous)
        .fill(
          LinearGradient(
            colors: [Color(red: 0.26, green: 0.62, blue: 0.98), Color(red: 0.12, green: 0.42, blue: 0.90)],
            startPoint: .top,
            endPoint: .bottom
          )
        )
      FinderFaceShape()
        .fill(Color(red: 0.86, green: 0.94, blue: 1.0))
        .frame(width: 38, height: 38)
        .clipShape(RoundedRectangle(cornerRadius: 9.5, style: .continuous))
      // Eyes and smile
      HStack(spacing: 11) {
        Capsule().fill(Color(red: 0.10, green: 0.22, blue: 0.45)).frame(width: 2.6, height: 6)
        Capsule().fill(Color(red: 0.10, green: 0.22, blue: 0.45)).frame(width: 2.6, height: 6)
      }
      .offset(y: -4)
      SmileArcShape()
        .stroke(Color(red: 0.10, green: 0.22, blue: 0.45), style: StrokeStyle(lineWidth: 2.2, lineCap: .round))
        .frame(width: 19, height: 8)
        .offset(y: 7)
    }
    .overlay(RoundedRectangle(cornerRadius: 9.5, style: .continuous).strokeBorder(Color.white.opacity(0.22), lineWidth: 0.5))
  }
}

private nonisolated struct FinderFaceShape: Shape {
  func path(in rect: CGRect) -> Path {
    var p = Path()
    p.move(to: CGPoint(x: rect.width * 0.50, y: 0))
    p.addLine(to: CGPoint(x: rect.width, y: 0))
    p.addLine(to: CGPoint(x: rect.width, y: rect.height))
    p.addLine(to: CGPoint(x: rect.width * 0.48, y: rect.height))
    p.addLine(to: CGPoint(x: rect.width * 0.54, y: rect.height * 0.62))
    p.addLine(to: CGPoint(x: rect.width * 0.42, y: rect.height * 0.62))
    p.closeSubpath()
    return p
  }
}

private nonisolated struct SmileArcShape: Shape {
  func path(in rect: CGRect) -> Path {
    var p = Path()
    p.move(to: CGPoint(x: 0, y: 0))
    p.addQuadCurve(to: CGPoint(x: rect.width, y: 0), control: CGPoint(x: rect.midX, y: rect.height))
    return p
  }
}

private struct BrowserDockIcon: View {
  var body: some View {
    ZStack {
      RoundedRectangle(cornerRadius: 9.5, style: .continuous)
        .fill(
          LinearGradient(
            colors: [Color(red: 0.96, green: 0.97, blue: 0.99), Color(red: 0.82, green: 0.86, blue: 0.92)],
            startPoint: .top,
            endPoint: .bottom
          )
        )
      Circle()
        .fill(
          LinearGradient(
            colors: [Color(red: 0.16, green: 0.64, blue: 0.98), Color(red: 0.12, green: 0.36, blue: 0.88)],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
          )
        )
        .frame(width: 28, height: 28)
      Image(systemName: "location.north.fill")
        .font(.system(size: 13, weight: .bold))
        .foregroundStyle(Color.white)
        .rotationEffect(.degrees(45))
    }
  }
}

private struct TerminalDockIcon: View {
  var body: some View {
    ZStack(alignment: .topLeading) {
      RoundedRectangle(cornerRadius: 9.5, style: .continuous)
        .fill(
          LinearGradient(
            colors: [Color(red: 0.18, green: 0.19, blue: 0.22), Color(red: 0.09, green: 0.09, blue: 0.11)],
            startPoint: .top,
            endPoint: .bottom
          )
        )
        .overlay(
          RoundedRectangle(cornerRadius: 9.5, style: .continuous)
            .strokeBorder(Color.white.opacity(0.24), lineWidth: 0.8)
        )
      Text(">_")
        .font(.system(size: 12.5, weight: .bold, design: .monospaced))
        .foregroundStyle(Color.white.opacity(0.92))
        .padding(.top, 7)
        .padding(.leading, 7)
    }
  }
}

private struct CodeEditorDockIcon: View {
  var body: some View {
    ZStack {
      RoundedRectangle(cornerRadius: 9.5, style: .continuous)
        .fill(
          LinearGradient(
            colors: [Color(red: 0.14, green: 0.18, blue: 0.27), Color(red: 0.08, green: 0.10, blue: 0.16)],
            startPoint: .top,
            endPoint: .bottom
          )
        )
        .overlay(
          RoundedRectangle(cornerRadius: 9.5, style: .continuous)
            .strokeBorder(Color.white.opacity(0.16), lineWidth: 0.7)
        )
      Image(systemName: "chevron.left.forwardslash.chevron.right")
        .font(.system(size: 14, weight: .bold))
        .foregroundStyle(
          LinearGradient(
            colors: [Color(red: 0.28, green: 0.74, blue: 0.99), Color(red: 0.16, green: 0.48, blue: 0.96)],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
          )
        )
    }
  }
}

private struct OrcaDockIcon: View {
  var body: some View {
    ZStack {
      RoundedRectangle(cornerRadius: 9.5, style: .continuous)
        .fill(
          LinearGradient(
            colors: [Color(red: 0.11, green: 0.14, blue: 0.24), Color(red: 0.05, green: 0.07, blue: 0.13)],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
          )
        )
        .overlay(
          RoundedRectangle(cornerRadius: 9.5, style: .continuous)
            .strokeBorder(Color(red: 0.36, green: 0.62, blue: 0.99).opacity(0.35), lineWidth: 0.9)
        )
      OrcaFinShape()
        .fill(
          LinearGradient(
            colors: [Color.white, Color(red: 0.62, green: 0.80, blue: 1.0)],
            startPoint: .top,
            endPoint: .bottom
          )
        )
        .frame(width: 24, height: 22)
    }
  }
}

private nonisolated struct OrcaFinShape: Shape {
  func path(in rect: CGRect) -> Path {
    let w = rect.width
    let h = rect.height
    var p = Path()
    p.move(to: CGPoint(x: w * 0.08, y: h * 0.78))
    p.addCurve(
      to: CGPoint(x: w * 0.56, y: h * 0.10),
      control1: CGPoint(x: w * 0.18, y: h * 0.22),
      control2: CGPoint(x: w * 0.38, y: h * 0.10)
    )
    p.addCurve(
      to: CGPoint(x: w * 0.92, y: h * 0.62),
      control1: CGPoint(x: w * 0.78, y: h * 0.10),
      control2: CGPoint(x: w * 0.92, y: h * 0.32)
    )
    p.addCurve(
      to: CGPoint(x: w * 0.34, y: h * 0.70),
      control1: CGPoint(x: w * 0.72, y: h * 0.48),
      control2: CGPoint(x: w * 0.50, y: h * 0.56)
    )
    p.addQuadCurve(
      to: CGPoint(x: w * 0.08, y: h * 0.78),
      control: CGPoint(x: w * 0.20, y: h * 0.82)
    )
    p.closeSubpath()
    return p
  }
}

private struct NotesDockIcon: View {
  var body: some View {
    ZStack(alignment: .top) {
      RoundedRectangle(cornerRadius: 9.5, style: .continuous)
        .fill(
          LinearGradient(
            colors: [Color(red: 0.98, green: 0.97, blue: 0.94), Color(red: 0.91, green: 0.89, blue: 0.85)],
            startPoint: .top,
            endPoint: .bottom
          )
        )
      RoundedRectangle(cornerRadius: 9.5, style: .continuous)
        .fill(Color(red: 0.97, green: 0.80, blue: 0.22))
        .frame(height: 11)
        .mask(
          VStack(spacing: 0) {
            Rectangle().frame(height: 11)
            Spacer(minLength: 0)
          }
        )
      VStack(spacing: 5) {
        Spacer().frame(height: 15)
        Capsule().fill(Color.black.opacity(0.14)).frame(width: 24, height: 1.8)
        Capsule().fill(Color.black.opacity(0.14)).frame(width: 24, height: 1.8)
        Capsule().fill(Color.black.opacity(0.12)).frame(width: 17, height: 1.8).frame(maxWidth: 24, alignment: .leading)
      }
    }
    .clipShape(RoundedRectangle(cornerRadius: 9.5, style: .continuous))
  }
}

private struct SettingsDockIcon: View {
  var body: some View {
    ZStack {
      RoundedRectangle(cornerRadius: 9.5, style: .continuous)
        .fill(
          LinearGradient(
            colors: [Color(red: 0.62, green: 0.64, blue: 0.68), Color(red: 0.34, green: 0.36, blue: 0.40)],
            startPoint: .top,
            endPoint: .bottom
          )
        )
      Image(systemName: "gearshape.fill")
        .font(.system(size: 20, weight: .regular))
        .foregroundStyle(Color(red: 0.22, green: 0.24, blue: 0.27))
    }
    .overlay(RoundedRectangle(cornerRadius: 9.5, style: .continuous).strokeBorder(Color.white.opacity(0.22), lineWidth: 0.5))
  }
}

private struct TrashDockIcon: View {
  var body: some View {
    ZStack {
      RoundedRectangle(cornerRadius: 9.5, style: .continuous)
        .fill(Color.white.opacity(0.10))
        .overlay(
          RoundedRectangle(cornerRadius: 9.5, style: .continuous)
            .strokeBorder(Color.white.opacity(0.16), lineWidth: 0.6)
        )
      Image(systemName: "trash")
        .font(.system(size: 16.5, weight: .medium))
        .foregroundStyle(Color.white.opacity(0.78))
    }
  }
}
