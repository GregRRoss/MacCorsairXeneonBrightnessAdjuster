#!/bin/bash
# Installs m1ddc if needed, the `xe` brightness command, and a Dock toggle for the Xeneon Edge.
set -euo pipefail

XE_PATH="${HOME}/.local/bin/xe"
APP_DIR="${HOME}/Applications"
APP_PATH="${APP_DIR}/XE.app"
APP_ID="com.local.xe-brightness"

if [[ -x /opt/homebrew/bin/brew ]]; then
  eval "$(/opt/homebrew/bin/brew shellenv)"
elif [[ -x /usr/local/bin/brew ]]; then
  eval "$(/usr/local/bin/brew shellenv)"
fi

if ! command -v m1ddc >/dev/null 2>&1; then
  if ! command -v brew >/dev/null 2>&1; then
    echo "Homebrew is required to install m1ddc." >&2
    exit 1
  fi
  echo "Installing m1ddc..."
  brew install m1ddc
fi

mkdir -p "${HOME}/.local/bin" "${APP_DIR}" "${APP_PATH}/Contents/MacOS" "${APP_PATH}/Contents/Resources"

cat > "${XE_PATH}" << 'EOF'
#!/bin/bash
# xe <0-100>  Set the Xeneon Edge luminance.
# xe --toggle  Set luminance to 100 when it is 0, otherwise set it to 0.
set -euo pipefail

setup_path() {
  if [[ -x /opt/homebrew/bin/brew ]]; then
    eval "$(/opt/homebrew/bin/brew shellenv)"
  elif [[ -x /usr/local/bin/brew ]]; then
    eval "$(/usr/local/bin/brew shellenv)"
  fi
}

ensure_m1ddc() {
  if command -v m1ddc >/dev/null 2>&1; then
    return 0
  fi
  if ! command -v brew >/dev/null 2>&1; then
    return 1
  fi
  brew install m1ddc
}

# Print a selector for `m1ddc display <selector>`.
# Detection uses `display list all`. The set command uses a UUID when one is available.
resolve_selector() {
  local list_all line token uuid
  list_all=$(m1ddc display list all 2>/dev/null || true)
  line=$(printf '%s\n' "${list_all}" | grep -i 'xeneon edge' | head -1 || true)
  if [[ -z "${line}" ]]; then
    return 1
  fi

  token=$(printf '%s\n' "${line}" | sed -n 's/.*(\([^)]*\)).*/\1/p' | tr -d '[:space:]')
  if [[ -z "${token}" ]]; then
    return 1
  fi

  # `display list all` sometimes prints the system UUID directly.
  if [[ "${token}" =~ ^[0-9A-Fa-f]{8}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{12}$ ]]; then
    printf '%s\n' "${token}"
    return 0
  fi

  # Current m1ddc prints the alphanumeric serial in that list. `display <UUID>`
  # needs the system UUID from `display list` for the same monitor.
  uuid=$(m1ddc display list 2>/dev/null | grep -i 'xeneon edge' | sed -n 's/.*(\([^)]*\)).*/\1/p' | tr -d '[:space:]' | head -1 || true)
  if [[ "${uuid}" =~ ^[0-9A-Fa-f]{8}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{12}$ ]]; then
    printf '%s\n' "${uuid}"
    return 0
  fi

  # The monitor is on the DDC scan and has no macOS UUID. This is the selector
  # m1ddc accepts for an entry from `display list all`.
  printf 'serial=%s\n' "${token}"
}

set_luminance() {
  local value=$1
  local selector

  if ! [[ "${value}" =~ ^[0-9]+$ ]] || (( 10#${value} > 100 )); then
    echo "Usage: xe <0-100>" >&2
    return 2
  fi

  selector=$(resolve_selector || true)
  if [[ -z "${selector}" ]]; then
    echo "Xeneon Edge was not found"
    return 1
  fi

  m1ddc display "${selector}" set luminance "${value}" >/dev/null
}

toggle_luminance() {
  local selector current target

  selector=$(resolve_selector || true)
  if [[ -z "${selector}" ]]; then
    exit 0
  fi

  current=$(m1ddc display "${selector}" get luminance 2>/dev/null | tr -d '[:space:]' || true)
  if ! [[ "${current}" =~ ^[0-9]+$ ]]; then
    exit 0
  fi

  if [[ "${current}" == "0" ]]; then
    target=100
  else
    target=0
  fi

  m1ddc display "${selector}" set luminance "${target}" >/dev/null 2>&1 || exit 0
}

setup_path
if ! ensure_m1ddc; then
  if [[ "${1:-}" == "--toggle" ]]; then
    exit 0
  fi
  echo "m1ddc is not installed and Homebrew is unavailable." >&2
  exit 1
fi

case "${1:-}" in
  --toggle)
    toggle_luminance
    ;;
  "")
    echo "Usage: xe <0-100>" >&2
    exit 1
    ;;
  *)
    if [[ $# -ne 1 ]]; then
      echo "Usage: xe <0-100>" >&2
      exit 1
    fi
    set_luminance "$1"
    ;;
esac
EOF
chmod 755 "${XE_PATH}"

cat > "${APP_PATH}/Contents/MacOS/XE" << EOF
#!/bin/bash
exec "${XE_PATH}" --toggle
EOF
chmod 755 "${APP_PATH}/Contents/MacOS/XE"

cat > "${APP_PATH}/Contents/Info.plist" << EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleDevelopmentRegion</key>
  <string>en</string>
  <key>CFBundleExecutable</key>
  <string>XE</string>
  <key>CFBundleIconFile</key>
  <string>AppIcon</string>
  <key>CFBundleIdentifier</key>
  <string>${APP_ID}</string>
  <key>CFBundleInfoDictionaryVersion</key>
  <string>6.0</string>
  <key>CFBundleName</key>
  <string>XE</string>
  <key>CFBundleDisplayName</key>
  <string>XE</string>
  <key>CFBundlePackageType</key>
  <string>APPL</string>
  <key>CFBundleShortVersionString</key>
  <string>1.0</string>
  <key>CFBundleVersion</key>
  <string>1</string>
  <key>LSMinimumSystemVersion</key>
  <string>12.0</string>
  <key>NSHighResolutionCapable</key>
  <true/>
</dict>
</plist>
EOF
printf 'APPL????' > "${APP_PATH}/Contents/PkgInfo"

icon_master=$(mktemp -d)/xe-icon.png
swift - "${icon_master}" << 'SWIFT'
import AppKit
import Foundation

guard CommandLine.arguments.count > 1 else {
    fputs("missing output path\n", stderr)
    exit(1)
}

let size = CGFloat(1024)
let image = NSImage(size: NSSize(width: size, height: size), flipped: false) { rect in
    NSColor(srgbRed: 0.055, green: 0.062, blue: 0.078, alpha: 1).setFill()
    rect.fill()

    let center = NSPoint(x: 512, y: 500)
    let gold = NSColor(srgbRed: 0.98, green: 0.78, blue: 0.28, alpha: 1)
    let dim = NSColor(srgbRed: 0.16, green: 0.18, blue: 0.22, alpha: 1)

    gold.setFill()
    let rayCount = 12
    for i in 0..<rayCount {
        let angle = (CGFloat(i) / CGFloat(rayCount)) * 2 * .pi - .pi / 2
        let inner: CGFloat = 292
        let outer: CGFloat = 418
        let half: CGFloat = 22
        let dx = cos(angle)
        let dy = sin(angle)
        let px = -dy
        let py = dx
        let tip = half * 0.28
        let ray = NSBezierPath()
        ray.move(to: NSPoint(x: center.x + dx * inner + px * half, y: center.y + dy * inner + py * half))
        ray.line(to: NSPoint(x: center.x + dx * outer + px * tip, y: center.y + dy * outer + py * tip))
        ray.line(to: NSPoint(x: center.x + dx * outer - px * tip, y: center.y + dy * outer - py * tip))
        ray.line(to: NSPoint(x: center.x + dx * inner - px * half, y: center.y + dy * inner - py * half))
        ray.close()
        ray.fill()
    }

    let discRect = NSRect(x: center.x - 214, y: center.y - 214, width: 428, height: 428)
    let disc = NSBezierPath(ovalIn: discRect)
    gold.setFill()
    disc.fill()

    NSGraphicsContext.current?.saveGraphicsState()
    disc.addClip()
    dim.setFill()
    NSRect(x: center.x + 8, y: discRect.minY, width: 220, height: discRect.height).fill()
    NSGraphicsContext.current?.restoreGraphicsState()

    let ring = NSBezierPath(ovalIn: discRect.insetBy(dx: -16, dy: -16))
    ring.lineWidth = 14
    gold.setStroke()
    ring.stroke()
    return true
}

guard let tiff = image.tiffRepresentation,
      let rep = NSBitmapImageRep(data: tiff),
      let png = rep.representation(using: .png, properties: [:]) else {
    fputs("failed to render icon\n", stderr)
    exit(1)
}

do {
    try png.write(to: URL(fileURLWithPath: CommandLine.arguments[1]))
} catch {
    fputs("failed to write icon\n", stderr)
    exit(1)
}
SWIFT

iconset=$(mktemp -d)/AppIcon.iconset
mkdir -p "${iconset}"
sips -z 16 16 "${icon_master}" --out "${iconset}/icon_16x16.png" >/dev/null
sips -z 32 32 "${icon_master}" --out "${iconset}/icon_16x16@2x.png" >/dev/null
sips -z 32 32 "${icon_master}" --out "${iconset}/icon_32x32.png" >/dev/null
sips -z 64 64 "${icon_master}" --out "${iconset}/icon_32x32@2x.png" >/dev/null
sips -z 128 128 "${icon_master}" --out "${iconset}/icon_128x128.png" >/dev/null
sips -z 256 256 "${icon_master}" --out "${iconset}/icon_128x128@2x.png" >/dev/null
sips -z 256 256 "${icon_master}" --out "${iconset}/icon_256x256.png" >/dev/null
sips -z 512 512 "${icon_master}" --out "${iconset}/icon_256x256@2x.png" >/dev/null
sips -z 512 512 "${icon_master}" --out "${iconset}/icon_512x512.png" >/dev/null
cp "${icon_master}" "${iconset}/icon_512x512@2x.png"
iconutil -c icns "${iconset}" -o "${APP_PATH}/Contents/Resources/AppIcon.icns"

xattr -cr "${APP_PATH}" 2>/dev/null || true
codesign --force --deep --sign - "${APP_PATH}" >/dev/null
/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f "${APP_PATH}" >/dev/null

python3 - "${APP_PATH}" "${APP_ID}" << 'PY'
import plistlib
import subprocess
import sys
from pathlib import Path
from urllib.parse import quote

app = Path(sys.argv[1]).resolve()
bundle_id = sys.argv[2]
url = "file://" + quote(app.as_posix(), safe="/")
if not url.endswith("/"):
    url += "/"

exported = Path("/tmp/com.apple.dock.xe.plist")
subprocess.run(["defaults", "export", "com.apple.dock", str(exported)], check=True)
with exported.open("rb") as handle:
    dock = plistlib.load(handle)

apps = dock.get("persistent-apps", [])
needle = app.name

def already_present(entry):
    data = entry.get("tile-data", {})
    if data.get("bundle-identifier") == bundle_id:
        return True
    file_data = data.get("file-data", {})
    raw = str(file_data.get("_CFURLString", ""))
    return needle in raw or "Xeneon%20Edge.app" in raw or quote(needle) in raw

if not any(already_present(entry) for entry in apps):
    apps.append({
        "tile-type": "file-tile",
        "tile-data": {
            "file-label": "XE",
            "bundle-identifier": bundle_id,
            "file-data": {
                "_CFURLString": url,
                "_CFURLStringType": 15,
            },
        },
    })
    dock["persistent-apps"] = apps
    with exported.open("wb") as handle:
        plistlib.dump(dock, handle)
    subprocess.run(["defaults", "import", "com.apple.dock", str(exported)], check=True)
    print("added")
else:
    print("present")
PY

killall Dock

echo "XE is in the Dock. It sets the Xeneon Edge to 100 when brightness is 0, and to 0 otherwise."
echo "Set a level from the terminal with: xe <0-100>"
