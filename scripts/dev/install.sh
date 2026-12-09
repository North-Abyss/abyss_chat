#!/usr/bin/env bash
set -e

# ==============================================================================
# Abyss Chat — One-Line Installer, Updater & Release Downloader
#
# Usage (one-line curl):
#   curl -fsSL https://raw.githubusercontent.com/North-Abyss/abyss_chat/main/scripts/dev/install.sh | bash
#   curl -fsSL https://raw.githubusercontent.com/North-Abyss/abyss_chat/main/scripts/dev/install.sh | bash -s -- --apt
#   curl -fsSL https://raw.githubusercontent.com/North-Abyss/abyss_chat/main/scripts/dev/install.sh | bash -s -- --download android
#   curl -fsSL https://raw.githubusercontent.com/North-Abyss/abyss_chat/main/scripts/dev/install.sh | bash -s -- --download linux
#   curl -fsSL https://raw.githubusercontent.com/North-Abyss/abyss_chat/main/scripts/dev/install.sh | bash -s -- --download windows
# ==============================================================================

REPO="North-Abyss/abyss_chat"
API_LATEST="https://api.github.com/repos/${REPO}/releases/latest"
MODE="auto"
TARGET=""

while [[ "$#" -gt 0 ]]; do
    case "$1" in
        --apt) MODE="apt"; shift ;;
        --download) MODE="download"; TARGET="${2:-}"; shift 2 ;;
        --update) MODE="apt"; shift ;;
        -h|--help)
            echo "Abyss Chat Installer & Updater"
            echo "  --apt                  Configure APT repo & install/update abyss-chat (Debian/Ubuntu)"
            echo "  --download <platform>  Download latest release asset (android|linux|windows|deb|rpm)"
            exit 0
            ;;
        *) shift ;;
    esac
done

install_or_update_apt() {
    local SUDO=""
    [[ "$EUID" -ne 0 ]] && SUDO="sudo"
    echo "Configuring Abyss Chat APT Repository..."
    $SUDO rm -f /etc/apt/sources.list.d/abysschat.list /etc/apt/sources.list.d/abysschat.sources /etc/apt/sources.list.d/abyss-chat.list /etc/apt/sources.list.d/abyss-chat.sources
    $SUDO tee /etc/apt/sources.list.d/abyss-chat.sources >/dev/null <<EOF
Types: deb
URIs: https://north-abyss.github.io/abyss_chat/apt/debian
Suites: /
Trusted: yes
EOF
    $SUDO apt-get update
    $SUDO apt-get install -y abyss-chat
    echo "✅ Abyss Chat installed/updated via APT!"
}

download_latest() {
    local pattern="abyss-chat"
    case "$TARGET" in
        android|apk) pattern="abyss-chat-universal.apk" ;;
        deb) pattern="abyss-chat-linux-x64.deb" ;;
        rpm) pattern=".rpm" ;;
        linux) pattern="abyss-chat-linux-portable.zip" ;;
        windows|exe) pattern="AbyssChat-Windows-Setup.exe" ;;
    esac
    echo "Fetching latest release asset matching '${pattern}' from ${REPO}..."
    local url
    url=$(curl -fsSL "$API_LATEST" | python3 -c "
import sys, json
data = json.load(sys.stdin)
pat = sys.argv[1]
for a in data.get('assets', []):
    if pat in a['name']:
        print(a['browser_download_url'])
        break
" "$pattern")
    if [[ -z "$url" ]]; then
        echo "❌ No matching release asset found for '${TARGET}'."
        exit 1
    fi
    local fname
    fname="$(basename "$url")"
    echo "Downloading $fname..."
    curl -fL --progress-bar -o "$fname" "$url"
    echo "✅ Downloaded: $fname"
}

if [[ "$MODE" == "apt" ]]; then
    install_or_update_apt
elif [[ "$MODE" == "download" ]]; then
    download_latest
else
    if command -v apt-get >/dev/null 2>&1; then
        install_or_update_apt
    else
        TARGET="linux"
        download_latest
    fi
fi
