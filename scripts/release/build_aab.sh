#!/bin/bash
set -e

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
APP_DIR="$ROOT_DIR/src"

# Extract the version number and build number (e.g., 1.1.6+2026120901) from src/pubspec.yaml
VERSION_FULL=$(grep '^version:' "$APP_DIR/pubspec.yaml" | awk '{print $2}')
VERSION=$(echo "$VERSION_FULL" | cut -d '+' -f 1)
BUILD=$(echo "$VERSION_FULL" | cut -d '+' -f 2)

echo "🛠️ Building App Bundle for Abyss Chat v$VERSION (Build $BUILD)..."
(cd "$APP_DIR" && flutter build appbundle --release --obfuscate --split-debug-info=build/debug-info)

# Ensure the releases directory exists at repo root
mkdir -p "$ROOT_DIR/releases"

# Copy and rename the generated .aab file
cp "$APP_DIR/build/app/outputs/bundle/release/app-release.aab" "$ROOT_DIR/releases/Abyss-Chat-v${VERSION}-${BUILD}.aab"

echo ""
echo "✅ Success! Your App Bundle is ready at: releases/Abyss-Chat-v${VERSION}-${BUILD}.aab"
