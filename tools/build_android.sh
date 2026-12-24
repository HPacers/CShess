#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
GODOT_BIN="${GODOT_BIN:-godot}"
ANDROID_HOME="${ANDROID_HOME:-$HOME/Android/Sdk}"
OUTPUT_DIR="${OUTPUT_DIR:-$ROOT_DIR/build}"
XDG_DATA_HOME="${XDG_DATA_HOME:-$HOME/.local/share}"
TEMPLATE_DIR="$XDG_DATA_HOME/godot/export_templates/4.3.stable"
APK_PATH="$OUTPUT_DIR/cshess-debug.apk"

if ! command -v "$GODOT_BIN" >/dev/null 2>&1 && [[ ! -x "$GODOT_BIN" ]]; then
  echo "Godot 4.3+ executable not found. Set GODOT_BIN=/path/to/godot" >&2
  exit 1
fi

if [[ -z "${JAVA_HOME:-}" ]]; then
  if command -v javac >/dev/null 2>&1; then
    JAVAC_PATH="$(readlink -f "$(command -v javac)")"
    JAVA_HOME="$(dirname "$(dirname "$JAVAC_PATH")")"
  else
    echo "JDK 17 is required. Set JAVA_HOME to a JDK 17 installation." >&2
    exit 1
  fi
fi

if [[ ! -d "$ANDROID_HOME" ]]; then
  echo "Android SDK not found at $ANDROID_HOME. Set ANDROID_HOME." >&2
  exit 1
fi

if [[ ! -f "$TEMPLATE_DIR/android_debug.apk" ]]; then
  echo "Godot 4.3 Android debug export template not found at $TEMPLATE_DIR" >&2
  echo "Install Godot export templates or set XDG_DATA_HOME." >&2
  exit 1
fi

export JAVA_HOME
export ANDROID_HOME
export XDG_DATA_HOME
export PATH="$JAVA_HOME/bin:$ANDROID_HOME/platform-tools:$ANDROID_HOME/build-tools/34.0.0:$PATH"

if ! command -v gradle >/dev/null 2>&1; then
  echo "Gradle 8.x is required. Add it to PATH or install the Android build template." >&2
  exit 1
fi

DEBUG_KEYSTORE="${DEBUG_KEYSTORE:-$HOME/.android/debug.keystore}"
if [[ ! -f "$DEBUG_KEYSTORE" ]]; then
  mkdir -p "$(dirname "$DEBUG_KEYSTORE")"
  keytool -genkeypair -v \
    -keystore "$DEBUG_KEYSTORE" \
    -alias androiddebugkey \
    -keyalg RSA -keysize 2048 -validity 10000 \
    -storepass android -keypass android \
    -dname "CN=Android Debug,O=Android,C=US" >/dev/null 2>&1
fi

GODOT_CONFIG_HOME="${GODOT_CONFIG_HOME:-${TMPDIR:-/tmp}/cshess-godot-config}"
mkdir -p "$GODOT_CONFIG_HOME/godot"
cat > "$GODOT_CONFIG_HOME/godot/editor_settings-4.3.tres" <<EOF
[gd_resource type="EditorSettings" format=3]

[resource]
export/android/java_sdk_path = "$JAVA_HOME"
export/android/android_sdk_path = "$ANDROID_HOME"
export/android/debug_keystore = "$DEBUG_KEYSTORE"
export/android/debug_keystore_user = "androiddebugkey"
export/android/debug_keystore_pass = "android"
EOF
export XDG_CONFIG_HOME="$GODOT_CONFIG_HOME"

mkdir -p "$OUTPUT_DIR"
rm -f "$APK_PATH"

"$GODOT_BIN" --headless --path "$ROOT_DIR" --editor --quit
"$GODOT_BIN" --headless --path "$ROOT_DIR" --export-debug "Android" "$APK_PATH"

if [[ ! -s "$APK_PATH" ]]; then
  echo "APK was not produced: $APK_PATH" >&2
  exit 1
fi

sha256sum "$APK_PATH"
echo "APK: $APK_PATH"
