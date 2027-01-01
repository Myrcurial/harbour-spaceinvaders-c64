// harbour-spaceinvaders-c64 gamepad launcher
// SPDX-License-Identifier: MIT

#ifndef SPACEINVADERS_GAMEPADBRIDGE_H
#define SPACEINVADERS_GAMEPADBRIDGE_H

#include <QObject>
#include <QString>

#include "Gamepad.h"

// Exposed to QML as the context property "gamepad". Reads Bluetooth/USB
// controllers straight from evdev and reports each press/release as the Qt
// key the Gamepad reader maps it to. QML decides what that key does.
class GamepadBridge : public QObject
{
    Q_OBJECT
    Q_PROPERTY(bool active READ active NOTIFY activeChanged)

public:
    explicit GamepadBridge(QObject *parent = 0);
    ~GamepadBridge();

    bool active() const;

    // Ask MCE to switch a dimmed display back on (gamepad press while dimmed).
    Q_INVOKABLE void wakeDimmedDisplay();
    Q_INVOKABLE void log(const QString &line);

signals:
    void gamepadKey(int key, bool pressed);
    void activeChanged();

private:
    void handleKey(int key, bool pressed);
    void logLine(const QString &line);
    bool inputAllowed() const;

    bool m_active;
    Gamepad m_gamepad;
};

#endif
