// harbour-spaceinvaders-c64 gamepad launcher
// SPDX-License-Identifier: MIT
//
// Loads /usr/share/harbour-spaceinvaders-c64/qml/harbour-spaceinvaders-c64.qml
// in a SailfishApp view and exposes the evdev gamepad reader to QML.

#include <sailfishapp.h>

#include <QGuiApplication>
#include <QQmlContext>
#include <QQuickView>
#include <QScopedPointer>

#include "GamepadBridge.h"

int main(int argc, char *argv[])
{
    QScopedPointer<QGuiApplication> app(SailfishApp::application(argc, argv));
    // Keep the existing app identity so saved state/config paths do not change.
    app->setOrganizationName(QStringLiteral("com.github.myrcurial"));
    app->setApplicationName(QStringLiteral("harbour-spaceinvaders-c64"));

    QScopedPointer<QQuickView> view(SailfishApp::createView());
    GamepadBridge gamepad;
    view->rootContext()->setContextProperty(QStringLiteral("gamepad"), &gamepad);
    view->setSource(SailfishApp::pathToMainQml());
    gamepad.log(QStringLiteral("APP_START version=%1 launcher=gamepad qml=%2 status=%3")
                    .arg(QStringLiteral(APP_VERSION), view->source().toString())
                    .arg(static_cast<int>(view->status())));
    view->showFullScreen();

    return app->exec();
}
