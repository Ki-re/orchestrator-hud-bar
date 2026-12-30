#!/bin/zsh
set -euo pipefail

ROOT="$(cd "$(dirname "$0")" && pwd)"
cd "$ROOT"

MODULE_CACHE="$ROOT/.build/module-cache"
TMP_DIR="$ROOT/.build/tmp"
mkdir -p "$MODULE_CACHE" "$TMP_DIR"
export CLANG_MODULE_CACHE_PATH="$MODULE_CACHE"
export SWIFTPM_MODULECACHE_OVERRIDE="$MODULE_CACHE"
export TMPDIR="$TMP_DIR"

SDK_PATH="$(xcrun --sdk macosx --show-sdk-path)"

APP_BIN=""
if swift build -c release --disable-sandbox 2>"$ROOT/.build/swiftpm.err"; then
  BIN_DIR="$(swift build -c release --disable-sandbox --show-bin-path)"
  APP_BIN="$BIN_DIR/OrchestratorHUDMenuBar"
elif grep -q 'couldNotFindTmpDir' "$ROOT/.build/swiftpm.err"; then
  mkdir -p "$ROOT/.build/manual-release"
  APP_BIN="$ROOT/.build/manual-release/OrchestratorHUDMenuBar"
  swiftc -O -parse-as-library \
    -module-cache-path "$MODULE_CACHE" -sdk "$SDK_PATH" \
    -swift-version 6 \
    -default-isolation MainActor \
    -target arm64-apple-macosx13.0 \
    -o "$APP_BIN" \
    "$ROOT"/Sources/OrchestratorHUDMenuBar/*.swift
else
  cat "$ROOT/.build/swiftpm.err" >&2
  exit 1
fi

VERIFICATION_BIN="$ROOT/.build/menu-bar-verification"
swiftc -module-cache-path "$MODULE_CACHE" -sdk "$SDK_PATH" -swift-version 6 -default-isolation MainActor -o "$VERIFICATION_BIN" \
  "$ROOT/Sources/OrchestratorHUDMenuBar/Models.swift" \
  "$ROOT/Sources/OrchestratorHUDMenuBar/CLI.swift" \
  "$ROOT/Sources/OrchestratorHUDMenuBar/ClaudeClient.swift" \
  "$ROOT/Tests/OrchestratorHUDMenuBarTests/main.swift"
"$VERIFICATION_BIN"

APP="$ROOT/dist/Orchestrator HUD.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$APP_BIN" "$APP/Contents/MacOS/OrchestratorHUD"
cp "$ROOT/Resources/Info.plist" "$APP/Contents/Info.plist"
chmod +x "$APP/Contents/MacOS/OrchestratorHUD"

MAKE_ICNS_BIN="$ROOT/.build/make-icns"
cat > "$TMP_DIR/make-icns.swift" <<'EOF'
import AppKit
import CoreGraphics
import Foundation

let args = CommandLine.arguments
guard args.count >= 2 else {
  fputs("Usage: make-icns <out.icns> [--png <out.png>]\n", stderr)
  exit(1)
}
let specs: [(Int, String)] = [
  (16, "icp4"),
  (32, "icp5"),
  (32, "ic11"),
  (64, "icp6"),
  (64, "ic12"),
  (128, "ic07"),
  (256, "ic13"),
  (256, "ic08"),
  (512, "ic14"),
  (512, "ic09"),
  (1024, "ic10")
]

func appendUInt32BE(_ value: UInt32, to data: inout Data) {
  var be = value.bigEndian
  withUnsafeBytes(of: &be) { data.append(contentsOf: $0) }
}

func makeStarPath(center: CGPoint, radius: CGFloat) -> CGPath {
  let path = CGMutablePath()
  let pinch = radius * 0.27
  path.move(to: CGPoint(x: center.x, y: center.y + radius))
  path.addQuadCurve(to: CGPoint(x: center.x + radius, y: center.y), control: CGPoint(x: center.x + pinch, y: center.y + pinch))
  path.addQuadCurve(to: CGPoint(x: center.x, y: center.y - radius), control: CGPoint(x: center.x + pinch, y: center.y - pinch))
  path.addQuadCurve(to: CGPoint(x: center.x - radius, y: center.y), control: CGPoint(x: center.x - pinch, y: center.y - pinch))
  path.addQuadCurve(to: CGPoint(x: center.x, y: center.y + radius), control: CGPoint(x: center.x - pinch, y: center.y + pinch))
  path.closeSubpath()
  return path
}

func renderIcon(size: Int) -> Data {
  let s = CGFloat(size)
  let colorSpace = CGColorSpaceCreateDeviceRGB()
  guard let ctx = CGContext(
    data: nil,
    width: size,
    height: size,
    bitsPerComponent: 8,
    bytesPerRow: 0,
    space: colorSpace,
    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
  ) else { exit(1) }

  ctx.setAllowsAntialiasing(true)
  ctx.setShouldAntialias(true)

  // Outer macOS squircle inset
  let inset = s * 0.08
  let rect = CGRect(x: inset, y: inset, width: s - inset * 2, height: s - inset * 2)
  let corner = rect.width * 0.225
  let bgPath = CGPath(roundedRect: rect, cornerWidth: corner, cornerHeight: corner, transform: nil)

  ctx.saveGState()
  ctx.addPath(bgPath)
  ctx.clip()

  // Obsidian vertical gradient (#121318 -> #1F222C)
  let colors = [
    CGColor(red: 0.122, green: 0.133, blue: 0.173, alpha: 1.0),
    CGColor(red: 0.067, green: 0.071, blue: 0.094, alpha: 1.0)
  ] as CFArray
  if let grad = CGGradient(colorsSpace: colorSpace, colors: colors, locations: [0.0, 1.0]) {
    ctx.drawLinearGradient(
      grad,
      start: CGPoint(x: rect.midX, y: rect.maxY),
      end: CGPoint(x: rect.midX, y: rect.minY),
      options: []
    )
  }

  // Subtle top glass glow
  let glowColors = [
    CGColor(red: 0.24, green: 0.50, blue: 0.96, alpha: 0.18),
    CGColor(red: 0.24, green: 0.50, blue: 0.96, alpha: 0.0)
  ] as CFArray
  if let glow = CGGradient(colorsSpace: colorSpace, colors: glowColors, locations: [0.0, 1.0]) {
    ctx.drawRadialGradient(
      glow,
      startCenter: CGPoint(x: rect.midX + s * 0.16, y: rect.midY + s * 0.16),
      startRadius: 0,
      endCenter: CGPoint(x: rect.midX + s * 0.16, y: rect.midY + s * 0.16),
      endRadius: rect.width * 0.55,
      options: []
    )
  }
  ctx.restoreGState()

  // Subtle outer border sheen
  ctx.saveGState()
  ctx.addPath(bgPath)
  ctx.setStrokeColor(CGColor(red: 1.0, green: 1.0, blue: 1.0, alpha: 0.14))
  ctx.setLineWidth(max(1.0, s * 0.014))
  ctx.strokePath()
  ctx.restoreGState()

  let center = CGPoint(x: s * 0.5, y: s * 0.5)
  let orbitRx = s * 0.315
  let orbitRy = s * 0.16
  let tilt = CGFloat(24.0 * Double.pi / 180.0)

  func orbitPoint(angle: CGFloat) -> CGPoint {
    let lx = cos(angle) * orbitRx
    let ly = sin(angle) * orbitRy
    return CGPoint(
      x: center.x + lx * cos(tilt) - ly * sin(tilt),
      y: center.y + lx * sin(tilt) + ly * cos(tilt)
    )
  }

  // Back orbital ellipse
  ctx.saveGState()
  ctx.translateBy(x: center.x, y: center.y)
  ctx.rotate(by: tilt)
  let orbitRect = CGRect(x: -orbitRx, y: -orbitRy, width: orbitRx * 2, height: orbitRy * 2)
  ctx.setStrokeColor(CGColor(red: 1.0, green: 1.0, blue: 1.0, alpha: 0.34))
  ctx.setLineWidth(max(1.2, s * 0.034))
  ctx.strokeEllipse(in: orbitRect)
  ctx.restoreGState()

  // Solid 4-point orchestrator command core
  ctx.saveGState()
  ctx.addPath(makeStarPath(center: center, radius: s * 0.142))
  ctx.setFillColor(CGColor(red: 1.0, green: 1.0, blue: 1.0, alpha: 0.96))
  ctx.fillPath()
  ctx.restoreGState()

  // Front lower orbital sweep (mathematically below the star)
  ctx.saveGState()
  ctx.translateBy(x: center.x, y: center.y)
  ctx.rotate(by: tilt)
  let arc = CGMutablePath()
  let start = CGFloat.pi * 1.06
  let end = CGFloat.pi * 1.94
  for step in 0...36 {
    let t = start + (end - start) * (CGFloat(step) / 36.0)
    let p = CGPoint(x: cos(t) * orbitRx, y: sin(t) * orbitRy)
    if step == 0 { arc.move(to: p) } else { arc.addLine(to: p) }
  }
  ctx.addPath(arc)
  ctx.setStrokeColor(CGColor(red: 1.0, green: 1.0, blue: 1.0, alpha: 0.94))
  ctx.setLineCap(.round)
  ctx.setLineWidth(max(1.2, s * 0.038))
  ctx.strokePath()
  ctx.restoreGState()

  // Satellite agent nodes aligned directly on the ellipse
  func drawNode(at p: CGPoint, radius: CGFloat, color: CGColor, ring: Bool = false) {
    let r = s * radius
    if ring {
      ctx.saveGState()
      ctx.setFillColor(CGColor(red: 0.098, green: 0.106, blue: 0.137, alpha: 1.0))
      ctx.fillEllipse(in: CGRect(x: p.x - r * 1.38, y: p.y - r * 1.38, width: r * 2.76, height: r * 2.76))
      ctx.restoreGState()
    }
    ctx.saveGState()
    ctx.setFillColor(color)
    ctx.fillEllipse(in: CGRect(x: p.x - r, y: p.y - r, width: r * 2, height: r * 2))
    ctx.restoreGState()
  }

  drawNode(at: orbitPoint(angle: CGFloat.pi * 1.08), radius: 0.042, color: CGColor(red: 1.0, green: 1.0, blue: 1.0, alpha: 0.94))
  drawNode(at: orbitPoint(angle: CGFloat.pi * 1.66), radius: 0.035, color: CGColor(red: 1.0, green: 1.0, blue: 1.0, alpha: 0.86))
  drawNode(at: orbitPoint(angle: 0.42), radius: 0.062, color: CGColor(red: 0.184, green: 0.486, blue: 0.965, alpha: 1.0), ring: true)

  guard let cgImage = ctx.makeImage() else { exit(1) }
  let bitmap = NSBitmapImageRep(cgImage: cgImage)
  guard let png = bitmap.representation(using: .png, properties: [:]) else { exit(1) }
  return png
}

var body = Data()
for (size, ostype) in specs {
  let png = renderIcon(size: size)
  body.append(contentsOf: ostype.utf8)
  appendUInt32BE(UInt32(8 + png.count), to: &body)
  body.append(png)
}

var icns = Data()
icns.append(contentsOf: "icns".utf8)
appendUInt32BE(UInt32(8 + body.count), to: &icns)
icns.append(body)
try icns.write(to: URL(fileURLWithPath: args[1]), options: .atomic)

if let pngFlag = args.firstIndex(of: "--png"), pngFlag + 1 < args.count {
  let iconPng = renderIcon(size: 256)
  try iconPng.write(to: URL(fileURLWithPath: args[pngFlag + 1]), options: .atomic)
}
EOF
DO_ZIP=0
DO_OPEN=0
EXPORT_ICON_PATH=""
while [[ "$#" -gt 0 ]]; do
  case "$1" in
    --zip) DO_ZIP=1 ;;
    --open) DO_OPEN=1 ;;
    --export-icon)
      shift
      if [[ "$#" -eq 0 ]]; then
        printf 'Missing path after --export-icon\n' >&2
        exit 1
      fi
      EXPORT_ICON_PATH="$1"
      ;;
  esac
  shift
done

swiftc -module-cache-path "$MODULE_CACHE" -sdk "$SDK_PATH" -o "$MAKE_ICNS_BIN" "$TMP_DIR/make-icns.swift"
if [[ -n "$EXPORT_ICON_PATH" ]]; then
  "$MAKE_ICNS_BIN" "$APP/Contents/Resources/AppIcon.icns" --png "$EXPORT_ICON_PATH"
else
  "$MAKE_ICNS_BIN" "$APP/Contents/Resources/AppIcon.icns"
fi

codesign --force --deep --sign - "$APP"
codesign --verify --deep --strict "$APP"
printf 'Built %s\n' "$APP"

if [[ "$DO_ZIP" -eq 1 ]]; then
  ZIP_PATH="$ROOT/dist/Orchestrator-HUD-macOS-arm64.zip"
  rm -f "$ZIP_PATH" "$ROOT/dist/SHA256SUMS.txt"
  ditto -c -k --sequesterRsrc --keepParent "$APP" "$ZIP_PATH"
  (cd "$ROOT/dist" && shasum -a 256 "Orchestrator-HUD-macOS-arm64.zip" > SHA256SUMS.txt)
  printf 'Packaged %s\n' "$ZIP_PATH"
fi

if [[ "$DO_OPEN" -eq 1 ]]; then
  open "$APP"
fi
