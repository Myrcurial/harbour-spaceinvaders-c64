// Copyright (c) 2026 Steve Hebert
// SPDX-License-Identifier: MIT

#ifndef SPACEINVADERS_GAMEPAD_H
#define SPACEINVADERS_GAMEPAD_H

#include <QMap>
#include <QSet>
#include <QString>
#include <QTimer>
#include <linux/input.h>
#include <functional>
#include <map>
#include <sys/types.h>
#include <vector>

class QSocketNotifier;

// Direct, non-exclusive evdev reader. No device number is assumed.
class Gamepad {
public:
    struct Io {
        int (*openDevice)(const char *path, int flags);
        ssize_t (*readDevice)(int fd, void *buf, size_t len);
        int (*controlDevice)(int fd, unsigned long request, void *arg);
        int (*closeDevice)(int fd);
    };

    Gamepad(std::function<void(int, bool)> key,
            std::function<void(const QString &)> log,
            std::function<bool()> active,
            const QString &directory = QStringLiteral("/dev/input"),
            const Io *io = 0);
    ~Gamepad();

    void start();
    void stop();
    void rescan();
    void suppress(); // Forget forwarded input when the application loses focus.

private:
    struct Axis {
        bool present;
        input_absinfo info;
        int state;
        Axis();
    };
    struct Button {
        int key;
        bool forwarded;
    };
    struct Device {
        QString path;
        QString name;
        int fd;
        dev_t dev;
        ino_t inode;
        QSocketNotifier *notifier;
        Axis axes[4];
        bool dpad[4];
        std::map<int, Button> buttons;
        bool legacyJoystick;
        bool dropped;
    };

    Gamepad(const Gamepad &);
    Gamepad &operator=(const Gamepad &);

    void openCandidate(const QString &path);
    void readDevice(Device *device);
    void processEvent(Device *device, const input_event &ev);
    void updateDirections(bool allowPress = true);
    void releaseDevice(Device *device);
    void removeDevice(const QString &path, const QString &reason);
    int buttonKey(const Device *device, int code) const;
    void logOnce(const QString &path, const QString &line);
    Device *find(const QString &path) const;

    std::function<void(int, bool)> m_key;
    std::function<void(const QString &)> m_log;
    std::function<bool()> m_active;
    QString m_directory;
    Io m_io;
    QTimer m_timer;
    std::vector<Device *> m_devices;
    QMap<QString, QString> m_lastMessages;
    bool m_physical[4];
    bool m_forwarded[4];
    bool m_started;
    bool m_scanningLogged;
};

#endif // SPACEINVADERS_GAMEPAD_H
