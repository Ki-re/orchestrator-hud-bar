import AppKit
import SwiftUI

enum HudBranding {
  static let menuBarIcon: NSImage = makeMenuBarTemplateIcon()

  static func menuBarCompositeImage(tone: HudAlertTone, badgeText: String) -> NSImage {
    let tint: NSColor = switch tone {
    case .problem:
      NSColor(srgbRed: 0.980, green: 0.278, blue: 0.255, alpha: 1.0)
    case .attention:
      NSColor(srgbRed: 0.961, green: 0.620, blue: 0.043, alpha: 1.0)
    case .normal:
      NSColor.labelColor
    }
    let font = NSFont.monospacedDigitSystemFont(ofSize: 11.0, weight: .bold)
    let attrs: [NSAttributedString.Key: Any] = [
      .font: font,
      .foregroundColor: NSColor.white
    ]
    let textSize = (badgeText as NSString).size(withAttributes: attrs)
    let pillWidth = max(18.0, ceil(textSize.width) + 10.0)
    let pillHeight: CGFloat = 15.0
    let gap: CGFloat = 3.0
    let totalWidth = ceil(18.0 + gap + pillWidth)
    let image = NSImage(size: NSSize(width: totalWidth, height: 18), flipped: false) { _ in
      drawConstellation(in: CGRect(x: 0, y: 0, width: 18, height: 18), color: tint, leadColor: tint)

      let pillRect = NSRect(x: 18.0 + gap, y: 1.5, width: pillWidth, height: pillHeight)
      tint.setFill()
      NSBezierPath(roundedRect: pillRect, xRadius: pillHeight * 0.5, yRadius: pillHeight * 0.5).fill()

      let textRect = NSRect(
        x: pillRect.midX - textSize.width * 0.5,
        y: pillRect.midY - textSize.height * 0.5 + 0.5,
        width: textSize.width,
        height: textSize.height
      )
      (badgeText as NSString).draw(in: textRect, withAttributes: attrs)
      return true
    }
    image.isTemplate = false
    return image
  }

  private static func drawConstellation(in rect: CGRect, color: NSColor, leadColor: NSColor) {
    let center = CGPoint(x: rect.midX, y: rect.midY)
    let rx: CGFloat = 7.4
    let ry: CGFloat = 3.8
    let tilt = CGFloat(24.0 * Double.pi / 180.0)

    func orbitPoint(angle: CGFloat) -> CGPoint {
      let lx = cos(angle) * rx
      let ly = sin(angle) * ry
      return CGPoint(
        x: center.x + lx * cos(tilt) - ly * sin(tilt),
        y: center.y + lx * sin(tilt) + ly * cos(tilt)
      )
    }

    // Back orbital ellipse
    let back = NSBezierPath()
    back.appendOval(in: NSRect(x: -rx, y: -ry, width: rx * 2, height: ry * 2))
    var backTransform = AffineTransform()
    backTransform.translate(x: center.x, y: center.y)
    backTransform.rotate(byRadians: tilt)
    back.transform(using: backTransform)
    back.lineWidth = 1.25
    color.withAlphaComponent(0.55).setStroke()
    back.stroke()

    // Solid 4-point command star core
    let star = NSBezierPath()
    let r: CGFloat = 3.45
    let pinch = r * 0.27
    star.move(to: CGPoint(x: center.x, y: center.y + r))
    star.curve(to: CGPoint(x: center.x + r, y: center.y), controlPoint1: CGPoint(x: center.x + pinch, y: center.y + pinch), controlPoint2: CGPoint(x: center.x + pinch, y: center.y + pinch))
    star.curve(to: CGPoint(x: center.x, y: center.y - r), controlPoint1: CGPoint(x: center.x + pinch, y: center.y - pinch), controlPoint2: CGPoint(x: center.x + pinch, y: center.y - pinch))
    star.curve(to: CGPoint(x: center.x - r, y: center.y), controlPoint1: CGPoint(x: center.x - pinch, y: center.y - pinch), controlPoint2: CGPoint(x: center.x - pinch, y: center.y - pinch))
    star.curve(to: CGPoint(x: center.x, y: center.y + r), controlPoint1: CGPoint(x: center.x - pinch, y: center.y + pinch), controlPoint2: CGPoint(x: center.x - pinch, y: center.y + pinch))
    star.close()
    color.setFill()
    star.fill()

    // Front lower orbital sweep
    let front = NSBezierPath()
    let start = CGFloat.pi * 1.06
    let end = CGFloat.pi * 1.94
    for step in 0...28 {
      let t = start + (end - start) * (CGFloat(step) / 28.0)
      let p = orbitPoint(angle: t)
      if step == 0 { front.move(to: p) } else { front.line(to: p) }
    }
    front.lineCapStyle = .round
    front.lineWidth = 1.4
    color.setStroke()
    front.stroke()

    // Satellite agent nodes aligned on the orbit
    let lead = orbitPoint(angle: 0.42)
    let leadR: CGFloat = 1.65
    leadColor.setFill()
    NSBezierPath(ovalIn: NSRect(x: lead.x - leadR, y: lead.y - leadR, width: leadR * 2, height: leadR * 2)).fill()

    let left = orbitPoint(angle: CGFloat.pi * 1.08)
    let leftR: CGFloat = 1.1
    color.setFill()
    NSBezierPath(ovalIn: NSRect(x: left.x - leftR, y: left.y - leftR, width: leftR * 2, height: leftR * 2)).fill()
  }

  private static func makeMenuBarTemplateIcon() -> NSImage {
    let image = NSImage(size: NSSize(width: 18, height: 18), flipped: false) { _ in
      drawConstellation(in: CGRect(x: 0, y: 0, width: 18, height: 18), color: .black, leadColor: .black)
      return true
    }
    image.isTemplate = true
    return image
  }
}

struct HudPalette: Sendable {
  let scheme: ColorScheme

  var isDark: Bool { scheme == .dark }

  var canvas: Color {
    isDark ? Color(red: 0.082, green: 0.082, blue: 0.090) : Color(red: 0.953, green: 0.957, blue: 0.969)
  }

  var card: Color {
    isDark ? Color(red: 0.118, green: 0.118, blue: 0.130) : Color.white
  }

  var cardBorder: Color {
    isDark ? Color.white.opacity(0.09) : Color.black.opacity(0.09)
  }

  var divider: Color {
    isDark ? Color.white.opacity(0.075) : Color.black.opacity(0.08)
  }

  var chip: Color {
    isDark ? Color(red: 0.173, green: 0.173, blue: 0.192) : Color(red: 0.910, green: 0.914, blue: 0.933)
  }

  var chipHover: Color {
    isDark ? Color(red: 0.215, green: 0.215, blue: 0.240) : Color(red: 0.855, green: 0.863, blue: 0.890)
  }

  var primaryText: Color {
    isDark ? Color.white.opacity(0.94) : Color.black.opacity(0.90)
  }

  var secondaryText: Color {
    isDark ? Color.white.opacity(0.56) : Color.black.opacity(0.56)
  }

  var tertiaryText: Color {
    isDark ? Color.white.opacity(0.40) : Color.black.opacity(0.40)
  }

  var accentBlue: Color {
    Color(red: 0.184, green: 0.486, blue: 0.965)
  }

  var activeTabTint: Color {
    accentBlue.opacity(isDark ? 0.22 : 0.14)
  }

  var activeTabIcon: Color {
    isDark ? Color(red: 0.34, green: 0.60, blue: 1.0) : accentBlue
  }

  var inactiveTabIcon: Color {
    isDark ? Color.white.opacity(0.58) : Color.black.opacity(0.52)
  }

  var warning: Color {
    Color(red: 0.961, green: 0.620, blue: 0.043)
  }

  var warningBanner: Color {
    Color(red: 0.886, green: 0.467, blue: 0.039)
  }

  var danger: Color {
    Color(red: 0.937, green: 0.267, blue: 0.267)
  }

  var dangerBanner: Color {
    Color(red: 0.824, green: 0.192, blue: 0.192)
  }

  var success: Color {
    Color(red: 0.133, green: 0.773, blue: 0.369)
  }

  var reserved: Color {
    Color(red: 0.506, green: 0.549, blue: 0.973)
  }

  var inputBackground: Color {
    isDark ? Color.black.opacity(0.28) : Color(red: 0.955, green: 0.957, blue: 0.970)
  }
}

extension HudAppearance {
  var colorScheme: ColorScheme? {
    switch self {
    case .dark: .dark
    case .light: .light
    case .system: nil
    }
  }
}

struct PressScaleButtonStyle: ButtonStyle {
  func makeBody(configuration: Configuration) -> some View {
    configuration.label
      .scaleEffect(configuration.isPressed ? 0.97 : 1.0)
      .animation(.easeOut(duration: 0.1), value: configuration.isPressed)
  }
}

struct VorssaintCard<Content: View>: View {
  @Environment(\.colorScheme) private var colorScheme
  let padding: CGFloat
  @ViewBuilder let content: () -> Content

  init(padding: CGFloat = 14, @ViewBuilder content: @escaping () -> Content) {
    self.padding = padding
    self.content = content
  }

  var body: some View {
    let palette = HudPalette(scheme: colorScheme)
    content()
      .padding(padding)
      .frame(maxWidth: .infinity, alignment: .leading)
      .background(palette.card, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
      .overlay(
        RoundedRectangle(cornerRadius: 14, style: .continuous)
          .strokeBorder(palette.cardBorder, lineWidth: 1)
      )
  }
}

struct VorssaintBanner: View {
  let title: String
  let subtitle: String
  let symbolName: String
  let buttonTitle: String
  let background: Color
  let action: () -> Void

  var body: some View {
    HStack(spacing: 11) {
      ZStack {
        Circle()
          .fill(Color.white.opacity(0.20))
          .frame(width: 28, height: 28)
        Image(systemName: symbolName)
          .font(.system(size: 13, weight: .bold))
          .foregroundStyle(.white)
      }

      VStack(alignment: .leading, spacing: 1) {
        Text(title)
          .font(.system(size: 13, weight: .semibold))
          .foregroundStyle(.white)
          .lineLimit(1)
        Text(subtitle)
          .font(.system(size: 11, weight: .medium))
          .foregroundStyle(Color.white.opacity(0.84))
          .lineLimit(1)
      }

      Spacer(minLength: 6)

      Button(action: action) {
        Text(buttonTitle)
          .font(.system(size: 12, weight: .semibold))
          .foregroundStyle(background)
          .padding(.horizontal, 12)
          .padding(.vertical, 5)
          .background(Color.white, in: Capsule())
      }
      .buttonStyle(PressScaleButtonStyle())
    }
    .padding(.horizontal, 13)
    .padding(.vertical, 10)
    .background(background, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
  }
}

final class LocalBoolState: ObservableObject {
  @Published var value: Bool

  init(_ initialValue: Bool = false) {
    self.value = initialValue
  }
}

struct VorssaintChip: View {
  @Environment(\.colorScheme) private var colorScheme
  @StateObject private var hoverState = LocalBoolState()

  let title: String
  var symbolName: String?
  let isSelected: Bool
  var activeColor: Color?
  var fullWidth = true
  let action: () -> Void

  var body: some View {
    let palette = HudPalette(scheme: colorScheme)
    let fill = isSelected
      ? (activeColor ?? palette.accentBlue)
      : (hoverState.value ? palette.chipHover : palette.chip)
    let foreground = isSelected ? Color.white : palette.primaryText

    Button(action: action) {
      HStack(spacing: 4) {
        if let symbolName {
          Image(systemName: symbolName)
            .font(.system(size: 10, weight: .semibold))
        }
        Text(title)
          .font(.system(size: 11.5, weight: .semibold))
          .lineLimit(1)
          .minimumScaleFactor(0.85)
      }
      .foregroundStyle(foreground)
      .frame(maxWidth: fullWidth ? .infinity : nil)
      .frame(height: 27)
      .padding(.horizontal, fullWidth ? 4 : 10)
      .background(fill, in: Capsule())
    }
    .buttonStyle(PressScaleButtonStyle())
    .onHover { hoverState.value = $0 }
  }
}

struct VorssaintSlotChip: View {
  @Environment(\.colorScheme) private var colorScheme
  @StateObject private var hoverState = LocalBoolState()

  let label: String
  let isRunning: Bool
  let isReserved: Bool
  let isSelected: Bool
  let action: () -> Void

  var body: some View {
    let palette = HudPalette(scheme: colorScheme)
    let baseFill: Color = if isRunning {
      palette.accentBlue
    } else if isReserved {
      palette.reserved.opacity(palette.isDark ? 0.28 : 0.20)
    } else {
      hoverState.value ? palette.chipHover : palette.chip
    }
    let foreground: Color = if isRunning {
      .white
    } else if isReserved {
      palette.isDark ? Color(red: 0.78, green: 0.81, blue: 1.0) : Color(red: 0.28, green: 0.30, blue: 0.72)
    } else {
      palette.primaryText
    }

    Button(action: action) {
      HStack(spacing: 4) {
        if isRunning {
          Circle()
            .fill(palette.success)
            .frame(width: 5, height: 5)
        } else if isReserved {
          Image(systemName: "lock.fill")
            .font(.system(size: 8.5, weight: .semibold))
        }
        Text(label)
          .font(.system(size: 11.5, weight: .semibold).monospacedDigit())
          .lineLimit(1)
      }
      .foregroundStyle(foreground)
      .frame(maxWidth: .infinity)
      .frame(height: 28)
      .background(baseFill, in: Capsule())
      .overlay(
        Capsule()
          .strokeBorder(isSelected ? Color.white.opacity(palette.isDark ? 0.85 : 0.0) : Color.clear, lineWidth: 1.5)
      )
      .overlay(
        Capsule()
          .strokeBorder(isSelected && !palette.isDark ? palette.accentBlue : Color.clear, lineWidth: 1.5)
      )
    }
    .buttonStyle(PressScaleButtonStyle())
    .onHover { hoverState.value = $0 }
  }
}

struct VorssaintFooterButton: View {
  @Environment(\.colorScheme) private var colorScheme
  @StateObject private var hoverState = LocalBoolState()

  let title: String
  let symbolName: String
  var isActive = false
  let action: () -> Void

  var body: some View {
    let palette = HudPalette(scheme: colorScheme)
    let background = isActive
      ? palette.activeTabTint
      : (hoverState.value ? palette.chip : palette.card)
    let border = isActive ? palette.accentBlue.opacity(0.45) : palette.cardBorder
    let foreground = isActive ? palette.activeTabIcon : palette.primaryText

    Button(action: action) {
      HStack(spacing: 6) {
        Image(systemName: symbolName)
          .font(.system(size: 12, weight: .medium))
        Text(title)
          .font(.system(size: 12.5, weight: .medium))
      }
      .foregroundStyle(foreground)
      .frame(maxWidth: .infinity)
      .frame(height: 36)
      .background(background, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
      .overlay(
        RoundedRectangle(cornerRadius: 10, style: .continuous)
          .strokeBorder(border, lineWidth: 1)
      )
    }
    .buttonStyle(PressScaleButtonStyle())
    .onHover { hoverState.value = $0 }
  }
}

struct VorssaintHeaderIconButton: View {
  @Environment(\.colorScheme) private var colorScheme
  @StateObject private var hoverState = LocalBoolState()

  let symbolName: String
  let help: String
  var isDisabled = false
  var isSpinning = false
  let action: () -> Void

  var body: some View {
    let palette = HudPalette(scheme: colorScheme)
    Button(action: action) {
      Group {
        if isSpinning {
          ProgressView()
            .controlSize(.small)
            .scaleEffect(0.72)
        } else {
          Image(systemName: symbolName)
            .font(.system(size: 12.5, weight: .medium))
            .foregroundStyle(hoverState.value ? palette.primaryText : palette.secondaryText)
        }
      }
      .frame(width: 26, height: 26)
      .background(
        RoundedRectangle(cornerRadius: 7, style: .continuous)
          .fill(hoverState.value ? palette.chip : Color.clear)
      )
    }
    .buttonStyle(PressScaleButtonStyle())
    .disabled(isDisabled)
    .help(help)
    .accessibilityLabel(help)
    .onHover { hoverState.value = $0 }
  }
}

struct VorssaintDisclosure<Content: View>: View {
  @Environment(\.colorScheme) private var colorScheme
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @StateObject private var expandedState: LocalBoolState

  let title: String
  @ViewBuilder let content: () -> Content

  init(_ title: String, initiallyExpanded: Bool = false, @ViewBuilder content: @escaping () -> Content) {
    self.title = title
    self._expandedState = StateObject(wrappedValue: LocalBoolState(initiallyExpanded))
    self.content = content
  }

  var body: some View {
    let palette = HudPalette(scheme: colorScheme)
    VStack(alignment: .leading, spacing: 8) {
      Button {
        if reduceMotion {
          expandedState.value.toggle()
        } else {
          withAnimation(.spring(response: 0.25, dampingFraction: 1.0)) {
            expandedState.value.toggle()
          }
        }
      } label: {
        HStack(spacing: 6) {
          Image(systemName: "chevron.right")
            .font(.system(size: 9.5, weight: .semibold))
            .rotationEffect(.degrees(expandedState.value ? 90 : 0))
            .foregroundStyle(palette.secondaryText)
          Text(title)
            .font(.system(size: 12, weight: .medium))
            .foregroundStyle(palette.secondaryText)
          Spacer()
        }
        .contentShape(Rectangle())
      }
      .buttonStyle(.plain)

      if expandedState.value {
        content()
          .transition(.opacity)
      }
    }
  }
}

struct VorssaintStatusBadge: View {
  let label: String
  let color: Color

  var body: some View {
    Text(label)
      .font(.system(size: 10.5, weight: .semibold))
      .foregroundStyle(color)
      .padding(.horizontal, 7)
      .padding(.vertical, 2)
      .background(color.opacity(0.14), in: Capsule())
  }
}

struct HudEmblemView: View {
  @Environment(\.colorScheme) private var colorScheme
  let dotColor: Color
  var ringTint: Color? = nil

  private let tilt = -24.0 * Double.pi / 180.0
  private let rx: CGFloat = 17.5
  private let ry: CGFloat = 8.2

  private func orbitPoint(angle: Double) -> CGSize {
    let x = CGFloat(cos(angle)) * rx
    let y = CGFloat(sin(angle)) * ry
    let rotX = x * CGFloat(cos(tilt)) - y * CGFloat(sin(tilt))
    let rotY = x * CGFloat(sin(tilt)) + y * CGFloat(cos(tilt))
    return CGSize(width: rotX, height: rotY)
  }

  var body: some View {
    let palette = HudPalette(scheme: colorScheme)
    let leadPos = orbitPoint(angle: -0.45)
    let leftPos = orbitPoint(angle: 2.85)
    let bottomPos = orbitPoint(angle: 1.05)

    ZStack {
      // Back tilted orbital ring
      Ellipse()
        .stroke(ringTint?.opacity(0.60) ?? palette.primaryText.opacity(0.36), lineWidth: 1.9)
        .frame(width: rx * 2, height: ry * 2)
        .rotationEffect(.degrees(-24))

      // Negative-space knockout halo around core
      CommandCoreShape()
        .fill(palette.canvas)
        .frame(width: 19, height: 19)

      // Solid 4-point orchestrator command core
      CommandCoreShape()
        .fill(palette.primaryText)
        .frame(width: 13.5, height: 13.5)

      // Front lower orbital sweep
      FrontOrbitArc()
        .stroke(ringTint?.opacity(0.95) ?? palette.primaryText.opacity(0.92), style: StrokeStyle(lineWidth: 2.1, lineCap: .round))
        .frame(width: rx * 2, height: ry * 2)
        .rotationEffect(.degrees(-24))

      // Satellite agent nodes aligned directly on the orbit
      Circle()
        .fill(palette.primaryText.opacity(0.90))
        .frame(width: 4.5, height: 4.5)
        .offset(leftPos)

      Circle()
        .fill(palette.primaryText.opacity(0.80))
        .frame(width: 3.8, height: 3.8)
        .offset(bottomPos)

      Circle()
        .fill(dotColor)
        .frame(width: 7.0, height: 7.0)
        .overlay(Circle().stroke(palette.canvas, lineWidth: 1.4))
        .offset(leadPos)
    }
    .frame(width: 44, height: 40)
    .accessibilityHidden(true)
  }
}

nonisolated struct AntigravityLogoShape: Shape {
  func path(in rect: CGRect) -> Path {
    // Normalized from official Google Antigravity arch bounds: x ∈ [-0.5, 24.6], y ∈ [0.5, 24.2]
    let minX: CGFloat = -0.5
    let maxX: CGFloat = 24.6
    let minY: CGFloat = 0.5
    let maxY: CGFloat = 24.2
    let srcW = maxX - minX
    let srcH = maxY - minY
    let scale = min(rect.width / srcW, rect.height / srcH)
    let offsetX = rect.midX - (minX + srcW * 0.5) * scale
    let offsetY = rect.midY - (minY + srcH * 0.5) * scale

    func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
      CGPoint(x: offsetX + x * scale, y: offsetY + y * scale)
    }

    var path = Path()
    path.move(to: pt(21.751, 22.607))
    path.addCurve(to: pt(23.259, 21.099), control1: pt(23.091, 23.612), control2: pt(25.101, 22.942))
    path.addCurve(to: pt(12.037, 1.000), control1: pt(17.730, 15.740), control2: pt(18.904, 1.000))
    path.addCurve(to: pt(0.815, 21.100), control1: pt(5.170, 1.000), control2: pt(6.342, 15.740))
    path.addCurve(to: pt(2.322, 22.606), control1: pt(-1.195, 23.109), control2: pt(0.982, 23.611))
    path.addCurve(to: pt(12.037, 12.892), control1: pt(7.514, 19.089), control2: pt(7.179, 12.892))
    path.addCurve(to: pt(21.751, 22.607), control1: pt(16.894, 12.892), control2: pt(16.559, 19.089))
    path.closeSubpath()
    return path
  }
}

nonisolated struct ClaudeLogoShape: Shape {
  func path(in rect: CGRect) -> Path {
    let center = CGPoint(x: rect.midX, y: rect.midY)
    let maxR = min(rect.width, rect.height) * 0.48
    var path = Path()

    // Solid inner hub matching Claude's organic spark core
    let hubR = maxR * 0.24
    path.addEllipse(in: CGRect(x: center.x - hubR, y: center.y - hubR, width: hubR * 2, height: hubR * 2))

    // 12 slightly varied rays with rounded outer tips
    let rays: [(deg: CGFloat, len: CGFloat, baseW: CGFloat, tipW: CGFloat)] = [
      (0, 0.96, 0.085, 0.145),
      (28, 0.80, 0.080, 0.130),
      (57, 1.00, 0.085, 0.150),
      (91, 0.82, 0.080, 0.130),
      (120, 0.98, 0.085, 0.148),
      (149, 0.78, 0.078, 0.128),
      (181, 0.95, 0.084, 0.142),
      (210, 0.84, 0.082, 0.134),
      (239, 0.99, 0.086, 0.150),
      (271, 0.80, 0.080, 0.132),
      (301, 0.96, 0.085, 0.145),
      (331, 0.78, 0.078, 0.128)
    ]

    for ray in rays {
      let rad = ray.deg * .pi / 180.0
      let dx = cos(rad)
      let dy = sin(rad)
      let px = -dy
      let py = dx
      let rTip = maxR * ray.len
      let tipR = maxR * ray.tipW * 0.5
      let baseR = maxR * ray.baseW * 0.5
      let baseDist = maxR * 0.12

      let tipCenter = CGPoint(x: center.x + dx * (rTip - tipR), y: center.y + dy * (rTip - tipR))
      let b1 = CGPoint(x: center.x + dx * baseDist + px * baseR, y: center.y + dy * baseDist + py * baseR)
      let b2 = CGPoint(x: center.x + dx * baseDist - px * baseR, y: center.y + dy * baseDist - py * baseR)
      let t1 = CGPoint(x: tipCenter.x + px * tipR, y: tipCenter.y + py * tipR)

      var rayPath = Path()
      rayPath.move(to: b1)
      rayPath.addLine(to: t1)
      rayPath.addArc(
        center: tipCenter,
        radius: tipR,
        startAngle: .radians(Double(rad) + .pi * 0.5),
        endAngle: .radians(Double(rad) - .pi * 0.5),
        clockwise: true
      )
      rayPath.addLine(to: b2)
      rayPath.closeSubpath()
      path.addPath(rayPath)
    }

    return path
  }
}

nonisolated struct GeminiStarShape: Shape {
  func path(in rect: CGRect) -> Path {
    let cx = rect.midX
    let cy = rect.midY
    let r = min(rect.width, rect.height) * 0.5
    var path = Path()
    path.move(to: CGPoint(x: cx, y: cy - r))
    path.addCurve(
      to: CGPoint(x: cx + r, y: cy),
      control1: CGPoint(x: cx, y: cy - r * 0.44),
      control2: CGPoint(x: cx + r * 0.44, y: cy)
    )
    path.addCurve(
      to: CGPoint(x: cx, y: cy + r),
      control1: CGPoint(x: cx + r * 0.44, y: cy),
      control2: CGPoint(x: cx, y: cy + r * 0.44)
    )
    path.addCurve(
      to: CGPoint(x: cx - r, y: cy),
      control1: CGPoint(x: cx, y: cy + r * 0.44),
      control2: CGPoint(x: cx - r * 0.44, y: cy)
    )
    path.addCurve(
      to: CGPoint(x: cx, y: cy - r),
      control1: CGPoint(x: cx - r * 0.44, y: cy),
      control2: CGPoint(x: cx, y: cy - r * 0.44)
    )
    path.closeSubpath()
    return path
  }
}

nonisolated struct CodexBlossomShape: Shape {
  func path(in rect: CGRect) -> Path {
    let cx = rect.midX
    let cy = rect.midY
    let s = min(rect.width, rect.height)
    let petalW = s * 0.36
    let petalH = s * 0.58
    let offset = s * 0.14
    var path = Path()
    for i in 0..<6 {
      let angle = CGFloat(i) * (.pi / 3.0)
      var t = CGAffineTransform.identity
      t = t.translatedBy(x: cx, y: cy)
      t = t.rotated(by: angle)
      t = t.translatedBy(x: offset * 0.35, y: -offset)
      let oval = Path(roundedRect: CGRect(x: -petalW * 0.5, y: -petalH * 0.5, width: petalW, height: petalH), cornerSize: CGSize(width: petalW * 0.5, height: petalW * 0.5))
      path.addPath(oval.applying(t))
    }
    return path
  }
}

nonisolated struct DeepSeekWhaleShape: Shape {
  func path(in rect: CGRect) -> Path {
    let s = min(rect.width, rect.height)
    let ox = rect.midX - s * 0.5
    let oy = rect.midY - s * 0.5
    func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
      CGPoint(x: ox + x * s, y: oy + y * s)
    }
    var path = Path()
    path.move(to: pt(0.16, 0.58))
    path.addCurve(to: pt(0.54, 0.24), control1: pt(0.16, 0.32), control2: pt(0.36, 0.20))
    path.addCurve(to: pt(0.84, 0.42), control1: pt(0.70, 0.27), control2: pt(0.80, 0.34))
    path.addCurve(to: pt(0.95, 0.26), control1: pt(0.88, 0.35), control2: pt(0.90, 0.28))
    path.addCurve(to: pt(0.90, 0.54), control1: pt(0.97, 0.36), control2: pt(0.95, 0.48))
    path.addCurve(to: pt(0.46, 0.78), control1: pt(0.82, 0.72), control2: pt(0.64, 0.80))
    path.addCurve(to: pt(0.16, 0.58), control1: pt(0.28, 0.76), control2: pt(0.16, 0.69))
    path.closeSubpath()
    return path
  }
}

nonisolated struct AmpBoltShape: Shape {
  func path(in rect: CGRect) -> Path {
    let s = min(rect.width, rect.height)
    let ox = rect.midX - s * 0.5
    let oy = rect.midY - s * 0.5
    func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
      CGPoint(x: ox + x * s, y: oy + y * s)
    }
    var path = Path()
    path.move(to: pt(0.56, 0.06))
    path.addLine(to: pt(0.18, 0.56))
    path.addLine(to: pt(0.48, 0.56))
    path.addLine(to: pt(0.42, 0.94))
    path.addLine(to: pt(0.82, 0.42))
    path.addLine(to: pt(0.52, 0.42))
    path.closeSubpath()
    return path
  }
}

nonisolated struct WindsurfWaveShape: Shape {
  func path(in rect: CGRect) -> Path {
    let s = min(rect.width, rect.height)
    let ox = rect.midX - s * 0.5
    let oy = rect.midY - s * 0.5
    func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
      CGPoint(x: ox + x * s, y: oy + y * s)
    }
    var path = Path()
    path.move(to: pt(0.08, 0.62))
    path.addCurve(to: pt(0.50, 0.24), control1: pt(0.20, 0.44), control2: pt(0.32, 0.24))
    path.addCurve(to: pt(0.92, 0.52), control1: pt(0.68, 0.24), control2: pt(0.78, 0.52))
    path.addCurve(to: pt(0.50, 0.48), control1: pt(0.76, 0.62), control2: pt(0.66, 0.48))
    path.addCurve(to: pt(0.08, 0.78), control1: pt(0.32, 0.48), control2: pt(0.22, 0.68))
    path.closeSubpath()
    return path
  }
}

struct AgentBrandIcon: View {
  @Environment(\.colorScheme) private var colorScheme
  let brand: AgentBrand
  var size: CGFloat = 14
  var monochromeColor: Color? = nil

  var body: some View {
    let palette = HudPalette(scheme: colorScheme)
    switch brand {
    case .claude:
      ClaudeLogoShape()
        .fill(monochromeColor ?? Color(red: 0.851, green: 0.467, blue: 0.341))
        .frame(width: size, height: size)
        .accessibilityHidden(true)

    case .antigravity:
      if let monochromeColor {
        AntigravityLogoShape()
          .fill(monochromeColor)
          .frame(width: size, height: size)
          .accessibilityHidden(true)
      } else {
        AntigravityLogoShape()
          .fill(
            LinearGradient(
              colors: [
                Color(red: 0.0, green: 0.725, blue: 0.361),
                Color(red: 0.984, green: 0.737, blue: 0.016),
                Color(red: 0.988, green: 0.255, blue: 0.239),
                Color(red: 0.192, green: 0.525, blue: 1.0)
              ],
              startPoint: .topLeading,
              endPoint: .bottomTrailing
            )
          )
          .overlay {
            AntigravityLogoShape()
              .fill(
                RadialGradient(
                  colors: [
                    Color(red: 0.192, green: 0.525, blue: 1.0).opacity(0.65),
                    Color.clear
                  ],
                  center: .bottom,
                  startRadius: 0,
                  endRadius: size * 0.85
                )
              )
          }
          .frame(width: size, height: size)
          .accessibilityHidden(true)
      }

    case .codex:
      CodexBlossomShape()
        .stroke(
          monochromeColor ?? Color(red: 0.063, green: 0.639, blue: 0.498),
          style: StrokeStyle(lineWidth: max(1.0, size * 0.088), lineCap: .round, lineJoin: .round)
        )
        .frame(width: size, height: size)
        .accessibilityHidden(true)

    case .opencode:
      let ink = monochromeColor ?? palette.primaryText
      ZStack(alignment: .bottom) {
        Rectangle()
          .strokeBorder(ink, lineWidth: max(1.6, size * 0.17))
        Rectangle()
          .fill(ink.opacity(0.32))
          .frame(height: size * 0.46)
          .padding(.horizontal, max(1.6, size * 0.17))
          .padding(.bottom, max(1.6, size * 0.17))
      }
      .frame(width: size * 0.82, height: size)
      .frame(width: size, height: size)
      .accessibilityHidden(true)

    case .gemini:
      GeminiStarShape()
        .fill(
          monochromeColor.map { LinearGradient(colors: [$0, $0], startPoint: .topLeading, endPoint: .bottomTrailing) }
            ?? LinearGradient(
              colors: [
                Color(red: 0.259, green: 0.522, blue: 0.957),
                Color(red: 0.608, green: 0.447, blue: 0.796),
                Color(red: 0.851, green: 0.396, blue: 0.439)
              ],
              startPoint: .topLeading,
              endPoint: .bottomTrailing
            )
        )
        .frame(width: size, height: size)
        .accessibilityHidden(true)

    case .cursor:
      if let monochromeColor {
        Path { p in
          let s = size
          p.move(to: CGPoint(x: s * 0.5, y: s * 0.06))
          p.addLine(to: CGPoint(x: s * 0.90, y: s * 0.28))
          p.addLine(to: CGPoint(x: s * 0.90, y: s * 0.72))
          p.addLine(to: CGPoint(x: s * 0.5, y: s * 0.94))
          p.addLine(to: CGPoint(x: s * 0.10, y: s * 0.72))
          p.addLine(to: CGPoint(x: s * 0.10, y: s * 0.28))
          p.closeSubpath()
        }
        .fill(monochromeColor)
        .frame(width: size, height: size)
        .accessibilityHidden(true)
      } else {
        ZStack {
          // Top face
          Path { p in
            let s = size
            p.move(to: CGPoint(x: s * 0.5, y: s * 0.06))
            p.addLine(to: CGPoint(x: s * 0.90, y: s * 0.28))
            p.addLine(to: CGPoint(x: s * 0.5, y: s * 0.50))
            p.addLine(to: CGPoint(x: s * 0.10, y: s * 0.28))
            p.closeSubpath()
          }
          .fill(Color(red: 0.894, green: 0.894, blue: 0.906))

          // Left face
          Path { p in
            let s = size
            p.move(to: CGPoint(x: s * 0.10, y: s * 0.28))
            p.addLine(to: CGPoint(x: s * 0.5, y: s * 0.50))
            p.addLine(to: CGPoint(x: s * 0.5, y: s * 0.94))
            p.addLine(to: CGPoint(x: s * 0.10, y: s * 0.72))
            p.closeSubpath()
          }
          .fill(Color(red: 0.443, green: 0.443, blue: 0.478))

          // Right face
          Path { p in
            let s = size
            p.move(to: CGPoint(x: s * 0.90, y: s * 0.28))
            p.addLine(to: CGPoint(x: s * 0.90, y: s * 0.72))
            p.addLine(to: CGPoint(x: s * 0.5, y: s * 0.94))
            p.addLine(to: CGPoint(x: s * 0.5, y: s * 0.50))
            p.closeSubpath()
          }
          .fill(Color(red: 0.247, green: 0.247, blue: 0.275))

          // Crisp directional pointer highlight
          Path { p in
            let s = size
            p.move(to: CGPoint(x: s * 0.50, y: s * 0.50))
            p.addLine(to: CGPoint(x: s * 0.80, y: s * 0.34))
            p.addLine(to: CGPoint(x: s * 0.50, y: s * 0.82))
            p.closeSubpath()
          }
          .fill(Color.white.opacity(0.88))
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
      }

    case .copilot:
      let fill = monochromeColor.map { LinearGradient(colors: [$0, $0], startPoint: .topLeading, endPoint: .bottomTrailing) }
        ?? LinearGradient(
          colors: [
            Color(red: 0.388, green: 0.400, blue: 0.945),
            Color(red: 0.220, green: 0.741, blue: 0.973)
          ],
          startPoint: .topLeading,
          endPoint: .bottomTrailing
        )
      ZStack {
        RoundedRectangle(cornerRadius: size * 0.34, style: .continuous)
          .strokeBorder(fill, lineWidth: max(1.4, size * 0.13))
          .frame(width: size * 0.96, height: size * 0.68)
        HStack(spacing: size * 0.20) {
          RoundedRectangle(cornerRadius: size * 0.1, style: .continuous)
            .fill(fill)
            .frame(width: size * 0.15, height: size * 0.24)
          RoundedRectangle(cornerRadius: size * 0.1, style: .continuous)
            .fill(fill)
            .frame(width: size * 0.15, height: size * 0.24)
        }
      }
      .frame(width: size, height: size)
      .accessibilityHidden(true)

    case .deepseek:
      ZStack {
        DeepSeekWhaleShape()
          .fill(monochromeColor ?? Color(red: 0.302, green: 0.420, blue: 0.996))
        Circle()
          .fill(Color.white.opacity(0.92))
          .frame(width: max(1.8, size * 0.13), height: max(1.8, size * 0.13))
          .offset(x: -size * 0.16, y: -size * 0.02)
      }
      .frame(width: size, height: size)
      .accessibilityHidden(true)

    case .pi:
      Text("π")
        .font(.system(size: size * 0.98, weight: .bold, design: .serif))
        .foregroundStyle(monochromeColor ?? Color(red: 0.659, green: 0.333, blue: 0.969))
        .frame(width: size, height: size)
        .accessibilityHidden(true)

    case .aider:
      let color = monochromeColor ?? Color(red: 0.133, green: 0.773, blue: 0.369)
      Path { p in
        let s = size
        p.move(to: CGPoint(x: s * 0.14, y: s * 0.26))
        p.addLine(to: CGPoint(x: s * 0.48, y: s * 0.50))
        p.addLine(to: CGPoint(x: s * 0.14, y: s * 0.74))
        p.move(to: CGPoint(x: s * 0.56, y: s * 0.74))
        p.addLine(to: CGPoint(x: s * 0.88, y: s * 0.74))
      }
      .stroke(color, style: StrokeStyle(lineWidth: max(1.6, size * 0.14), lineCap: .round, lineJoin: .round))
      .frame(width: size, height: size)
      .accessibilityHidden(true)

    case .amp:
      AmpBoltShape()
        .fill(
          monochromeColor.map { LinearGradient(colors: [$0, $0], startPoint: .top, endPoint: .bottom) }
            ?? LinearGradient(
              colors: [
                Color(red: 0.976, green: 0.451, blue: 0.086),
                Color(red: 0.937, green: 0.267, blue: 0.267)
              ],
              startPoint: .top,
              endPoint: .bottom
            )
        )
        .frame(width: size, height: size)
        .accessibilityHidden(true)

    case .windsurf:
      WindsurfWaveShape()
        .fill(
          monochromeColor.map { LinearGradient(colors: [$0, $0], startPoint: .leading, endPoint: .trailing) }
            ?? LinearGradient(
              colors: [
                Color(red: 0.024, green: 0.714, blue: 0.831),
                Color(red: 0.145, green: 0.388, blue: 0.922)
              ],
              startPoint: .leading,
              endPoint: .trailing
            )
        )
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
  }
}

struct AgentLogoBadge: View {
  @Environment(\.colorScheme) private var colorScheme
  let provider: String
  var isEnabled: Bool = true
  var size: CGFloat = 14

  var body: some View {
    let palette = HudPalette(scheme: colorScheme)
    if let brand = AgentBrand.match(provider) {
      AgentBrandIcon(brand: brand, size: size)
        .frame(width: 22, height: 22)
        .background(
          RoundedRectangle(cornerRadius: 6, style: .continuous)
            .fill(palette.chip.opacity(isEnabled ? 0.92 : 0.45))
        )
        .overlay(
          RoundedRectangle(cornerRadius: 6, style: .continuous)
            .strokeBorder(palette.cardBorder, lineWidth: 1)
        )
        .opacity(isEnabled ? 1.0 : 0.5)
        .help(brand.displayName)
        .accessibilityLabel(brand.displayName)
    } else {
      VorssaintStatusBadge(
        label: provider,
        color: isEnabled ? palette.accentBlue : palette.secondaryText
      )
    }
  }
}

private nonisolated struct CommandCoreShape: Shape {
  func path(in rect: CGRect) -> Path {
    let cx = rect.midX
    let cy = rect.midY
    let r = min(rect.width, rect.height) * 0.5
    let pinch = r * 0.28
    var path = Path()
    path.move(to: CGPoint(x: cx, y: cy - r))
    path.addQuadCurve(to: CGPoint(x: cx + r, y: cy), control: CGPoint(x: cx + pinch, y: cy - pinch))
    path.addQuadCurve(to: CGPoint(x: cx, y: cy + r), control: CGPoint(x: cx + pinch, y: cy + pinch))
    path.addQuadCurve(to: CGPoint(x: cx - r, y: cy), control: CGPoint(x: cx - pinch, y: cy + pinch))
    path.addQuadCurve(to: CGPoint(x: cx, y: cy - r), control: CGPoint(x: cx - pinch, y: cy - pinch))
    path.closeSubpath()
    return path
  }
}

private nonisolated struct FrontOrbitArc: Shape {
  func path(in rect: CGRect) -> Path {
    var path = Path()
    let rx = rect.width * 0.5
    let ry = rect.height * 0.5
    let cx = rect.midX
    let cy = rect.midY
    let startAngle = CGFloat.pi * 0.08
    let endAngle = CGFloat.pi * 0.92
    let steps = 28
    for step in 0...steps {
      let t = startAngle + (endAngle - startAngle) * (CGFloat(step) / CGFloat(steps))
      let point = CGPoint(x: cx + cos(t) * rx, y: cy + sin(t) * ry)
      if step == 0 {
        path.move(to: point)
      } else {
        path.addLine(to: point)
      }
    }
    return path
  }
}

nonisolated struct FlowRowLayout: Layout {
  var spacing: CGFloat = 6

  func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
    let maxWidth = proposal.width ?? .greatestFiniteMagnitude
    var currentX: CGFloat = 0
    var currentY: CGFloat = 0
    var rowHeight: CGFloat = 0
    var totalWidth: CGFloat = 0

    for subview in subviews {
      let size = subview.sizeThatFits(.unspecified)
      if currentX > 0 && currentX + size.width > maxWidth {
        totalWidth = max(totalWidth, currentX - spacing)
        currentX = 0
        currentY += rowHeight + spacing
        rowHeight = 0
      }
      currentX += size.width + spacing
      rowHeight = max(rowHeight, size.height)
    }
    totalWidth = max(totalWidth, max(0, currentX - spacing))
    return CGSize(width: min(totalWidth, maxWidth), height: currentY + rowHeight)
  }

  func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
    var currentX = bounds.minX
    var currentY = bounds.minY
    var rowHeight: CGFloat = 0

    for subview in subviews {
      let size = subview.sizeThatFits(.unspecified)
      if currentX > bounds.minX && currentX + size.width > bounds.maxX {
        currentX = bounds.minX
        currentY += rowHeight + spacing
        rowHeight = 0
      }
      subview.place(at: CGPoint(x: currentX, y: currentY), proposal: ProposedViewSize(size))
      currentX += size.width + spacing
      rowHeight = max(rowHeight, size.height)
    }
  }
}
