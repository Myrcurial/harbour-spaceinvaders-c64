// harbour-spaceinvaders-c64 gamepad launcher
// SPDX-License-Identifier: MIT

#include "GamepadBridge.h"

#include <QDBusConnection>
#include <QDBusMessage>
#include <QDateTime>
#include <QGuiApplication>
#include <cstdio>

GamepadBridge::GamepadBridge(QObject *parent)
    : QObject(parent),
      m_active(qGuiApp && qGuiApp->applicationState() == Qt::ApplicationActive),
      m_gamepad([this](int key, bool pressed) { handleKey(key, pressed); },
                [this](const QString &line) { logLine(line); },
                [this]() { return inputAllowed(); })
{
    if (qGuiApp) {
        connect(qGuiApp, &QGuiApplication::applicationStateChanged, this,
                [this](Qt::ApplicationState state) {
            const bool nowActive = state == Qt::ApplicationActive;
            if (nowActive == m_active) return;
            if (!nowActive) {
                // Forget held buttons so nothing stays "pressed" on return.
                m_gamepad.suppress();
            }
            m_active = nowActive;
            logLine(QStringLiteral("APP_STATE active=%1").arg(nowActive ? 1 : 0));
            emit activeChanged();
        });
    }
    m_gamepad.start();
}

GamepadBridge::~GamepadBridge()
{
    m_gamepad.stop();
}

bool GamepadBridge::active() const
{
    return m_active;
}

bool GamepadBridge::inputAllowed() const
{
    return qGuiApp && qGuiApp->applicationState() == Qt::ApplicationActive;
}

void GamepadBridge::handleKey(int key, bool pressed)
{
    if (!inputAllowed()) return;
    emit gamepadKey(key, pressed);
}

void GamepadBridge::logLine(const QString &line)
{
    const QString stamped = QDateTime::currentDateTime().toString(QStringLiteral("HH:mm:ss.zzz"))
            + QLatin1Char(' ') + line;
    std::fprintf(stderr, "harbour-spaceinvaders-c64: %s\n", stamped.toLocal8Bit().constData());
    std::fflush(stderr);
}

void GamepadBridge::log(const QString &line)
{
    logLine(line);
}

void GamepadBridge::wakeDimmedDisplay()
{
    if (!inputAllowed()) return;
    QDBusMessage msg = QDBusMessage::createMethodCall(
        QStringLiteral("com.nokia.mce"),
        QStringLiteral("/com/nokia/mce/request"),
        QStringLiteral("com.nokia.mce.request"),
        QStringLiteral("req_display_state_on"));
    const bool sent = QDBusConnection::systemBus().send(msg);
    logLine(QStringLiteral("DISPLAY_WAKE source=gamepad sent=%1").arg(sent ? 1 : 0));
}
