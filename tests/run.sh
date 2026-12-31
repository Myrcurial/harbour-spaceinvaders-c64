#!/bin/sh
# Game rules (node) and key handling + screenshot (Qt 5 qmltestrunner).
set -e
cd "$(dirname "$0")/.."
node tests/logic.test.js
if [ -z "$QT_PLUGIN_PATH" ] && [ -d /nix/store ]; then
    for d in /nix/store/*qtbase-5*-bin/lib/qt-5*/plugins; do [ -d "$d" ] && export QT_PLUGIN_PATH="$d"; done
    for d in /nix/store/*qtdeclarative-5*-bin/lib/qt-5*/qml; do [ -d "$d" ] && export QML2_IMPORT_PATH="$d"; done
fi
if [ -z "$QT_PLUGIN_PATH" ] && [ -d /opt/homebrew/opt/qt@5 ]; then
    export PATH="/opt/homebrew/opt/qt@5/bin:$PATH"
    export QT_PLUGIN_PATH="/opt/homebrew/opt/qt@5/plugins"
    export QML2_IMPORT_PATH="/opt/homebrew/opt/qt@5/qml"
fi
QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software qmltestrunner -input tests