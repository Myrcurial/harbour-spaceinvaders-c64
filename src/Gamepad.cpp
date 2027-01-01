// Copyright (c) 2026 Steve Hebert
// SPDX-License-Identifier: MIT

#include "Gamepad.h"

#include <QDir>
#include <QFile>
#include <QSocketNotifier>
#include <cerrno>
#include <cstring>
#include <fcntl.h>
#include <sys/ioctl.h>
#include <sys/stat.h>
#include <unistd.h>
#include <utility>

namespace {

const int kAxisCodes[4] = { ABS_X, ABS_Y, ABS_HAT0X, ABS_HAT0Y };
// Direction order: Up, Down, Left, Right.
const int kDirectionKeys[4] = { Qt::Key_Up, Qt::Key_Down, Qt::Key_Left, Qt::Key_Right };

template <int N>
struct Bits {
    unsigned char data[(N + 7) / 8];
    Bits() { std::memset(data, 0, sizeof(data)); }
    bool test(int bit) const {
        return bit >= 0 && bit < N && (data[bit / 8] & (1U << (bit % 8))) != 0;
    }
};

int realOpen(const char *path, int flags) { return ::open(path, flags); }
ssize_t realRead(int fd, void *buf, size_t len) { return ::read(fd, buf, len); }
int realControl(int fd, unsigned long request, void *arg) { return ::ioctl(fd, request, arg); }
int realClose(int fd) { return ::close(fd); }

int axisState(const input_absinfo &info, int previous, int value)
{
    const double range = static_cast<double>(info.maximum) - static_cast<double>(info.minimum);
    if (range <= 0.0) {
        return 0;
    }
    const double f = (static_cast<double>(value) - static_cast<double>(info.minimum)) / range;
    if (f <= 0.25) return -1;
    if (f >= 0.75) return 1;
    // Small hysteresis prevents repeated hops from noise near a threshold.
    if (previous < 0 && f < 0.35) return -1;
    if (previous > 0 && f > 0.65) return 1;
    return 0;
}

bool isEventName(const QString &name)
{
    if (!name.startsWith(QStringLiteral("event")) || name.size() <= 5) {
        return false;
    }
    for (int i = 5; i < name.size(); ++i) {
        if (name.at(i) < QLatin1Char('0') || name.at(i) > QLatin1Char('9')) {
            return false;
        }
    }
    return true;
}

} // namespace

Gamepad::Axis::Axis() : present(false), state(0)
{
    std::memset(&info, 0, sizeof(info));
}

Gamepad::Gamepad(std::function<void(int, bool)> key,
                 std::function<void(const QString &)> log,
                 std::function<bool()> active,
                 const QString &directory,
                 const Io *io)
    : m_key(key),
      m_log(log),
      m_active(active),
      m_directory(directory),
      m_started(false),
      m_scanningLogged(false)
{
    if (io) {
        m_io = *io;
    } else {
        m_io.openDevice = realOpen;
        m_io.readDevice = realRead;
        m_io.controlDevice = realControl;
        m_io.closeDevice = realClose;
    }
    for (int i = 0; i < 4; ++i) {
        m_physical[i] = false;
        m_forwarded[i] = false;
    }
    m_timer.setInterval(2000);
    QObject::connect(&m_timer, &QTimer::timeout, &m_timer, [this]() { rescan(); });
}

Gamepad::~Gamepad()
{
    stop();
}

void Gamepad::start()
{
    if (m_started) return;
    m_started = true;
    rescan();
    m_timer.start();
}

void Gamepad::stop()
{
    m_timer.stop();
    for (size_t i = 0; i < m_devices.size(); ++i) {
        Device *d = m_devices[i];
        delete d->notifier;
        m_io.closeDevice(d->fd);
        delete d;
    }
    m_devices.clear();
    m_started = false;
}

Gamepad::Device *Gamepad::find(const QString &path) const
{
    for (size_t i = 0; i < m_devices.size(); ++i) {
        if (m_devices[i]->path == path) return m_devices[i];
    }
    return 0;
}

void Gamepad::logOnce(const QString &path, const QString &line)
{
    if (m_lastMessages.value(path) != line) {
        m_lastMessages[path] = line;
        m_log(line);
    }
}

int Gamepad::buttonKey(const Device *d, int code) const
{
    switch (code) {
    case BTN_SOUTH:
        return Qt::Key_Return;
    case BTN_START:
        // Start is kept separate from A so QML can map
        // it to start/pause depending on the arcade mode.
        return Qt::Key_Launch0;
    case BTN_EAST:
        return Qt::Key_Back;
    case BTN_SELECT:
    case BTN_WEST:
        return Qt::Key_P;
    case BTN_NORTH:
        return Qt::Key_NumberSign;
    case BTN_TRIGGER:
        return d->legacyJoystick ? Qt::Key_Return : 0;
    case BTN_THUMB:
        return d->legacyJoystick ? Qt::Key_Back : 0;
    default:
        return 0;
    }
}

void Gamepad::rescan()
{
    QDir dir(m_directory);
    const QStringList names = dir.entryList(QDir::AllEntries | QDir::System | QDir::Hidden | QDir::NoDotAndDotDot,
                                            QDir::Name);
    QSet<QString> paths;
    for (int i = 0; i < names.size(); ++i) {
        if (isEventName(names.at(i))) {
            paths.insert(dir.absoluteFilePath(names.at(i)));
        }
    }

    std::vector<std::pair<QString, QString> > stale;
    for (size_t i = 0; i < m_devices.size(); ++i) {
        Device *d = m_devices[i];
        struct stat st;
        int version = 0;
        if (!paths.contains(d->path) || ::stat(QFile::encodeName(d->path).constData(), &st) != 0) {
            stale.push_back(std::make_pair(d->path, QStringLiteral("removed")));
        } else if (st.st_dev != d->dev || st.st_ino != d->inode) {
            stale.push_back(std::make_pair(d->path, QStringLiteral("replaced")));
        } else if (m_io.controlDevice(d->fd, EVIOCGVERSION, &version) < 0 && errno == ENODEV) {
            stale.push_back(std::make_pair(d->path, QStringLiteral("disconnected")));
        }
    }
    for (size_t i = 0; i < stale.size(); ++i) {
        removeDevice(stale[i].first, stale[i].second);
    }

    for (int i = 0; i < names.size(); ++i) {
        if (!isEventName(names.at(i))) continue;
        const QString path = dir.absoluteFilePath(names.at(i));
        if (!find(path)) {
            openCandidate(path);
        }
    }

    const QList<QString> known = m_lastMessages.keys();
    for (int i = 0; i < known.size(); ++i) {
        if (!paths.contains(known.at(i))) {
            m_lastMessages.remove(known.at(i));
        }
    }

    if (!m_scanningLogged) {
        m_scanningLogged = true;
        m_log(QStringLiteral("GAMEPAD_SCAN directory=%1 devices=%2 rescanMs=2000")
                  .arg(m_directory).arg(static_cast<int>(m_devices.size())));
    }
}

void Gamepad::openCandidate(const QString &path)
{
    const int fd = m_io.openDevice(QFile::encodeName(path).constData(),
                                   O_RDONLY | O_NONBLOCK | O_CLOEXEC | O_NOCTTY);
    if (fd < 0) {
        const int err = errno;
        if (err != ENOENT) {
            logOnce(path, QStringLiteral("GAMEPAD_OPEN_FAILED path=%1 error=%2")
                              .arg(path, QString::fromLocal8Bit(std::strerror(err))));
        }
        return;
    }

    Bits<EV_MAX + 1> events;
    Bits<KEY_CNT> keys;
    Bits<ABS_CNT> abs;
    Bits<INPUT_PROP_MAX + 1> props;
    if (m_io.controlDevice(fd, EVIOCGBIT(0, sizeof(events.data)), events.data) < 0) {
        m_io.closeDevice(fd);
        return;
    }
    if (events.test(EV_KEY)) {
        m_io.controlDevice(fd, EVIOCGBIT(EV_KEY, sizeof(keys.data)), keys.data);
    }
    if (events.test(EV_ABS)) {
        m_io.controlDevice(fd, EVIOCGBIT(EV_ABS, sizeof(abs.data)), abs.data);
    }
    m_io.controlDevice(fd, EVIOCGPROP(sizeof(props.data)), props.data);

    bool joystickButtons = false;
    for (int c = BTN_JOYSTICK; c <= BTN_THUMBR; ++c) {
        if (keys.test(c)) {
            joystickButtons = true;
            break;
        }
    }
    bool dpad = false;
    for (int c = BTN_DPAD_UP; c <= BTN_DPAD_RIGHT; ++c) {
        if (keys.test(c)) dpad = true;
    }

    const bool gamepad = keys.test(BTN_SOUTH);
    const bool joystick = !props.test(INPUT_PROP_ACCELEROMETER) && joystickButtons &&
                          ((abs.test(ABS_X) && abs.test(ABS_Y)) ||
                           (abs.test(ABS_HAT0X) && abs.test(ABS_HAT0Y)) || dpad);
    if (!gamepad && !joystick) {
        m_io.closeDevice(fd);
        return;
    }

    struct stat st;
    if (::fstat(fd, &st) != 0) {
        m_io.closeDevice(fd);
        return;
    }

    Device *d = new Device();
    d->path = path;
    d->fd = fd;
    d->dev = st.st_dev;
    d->inode = st.st_ino;
    d->notifier = 0;
    d->legacyJoystick = !gamepad;
    d->dropped = false;
    for (int i = 0; i < 4; ++i) d->dpad[i] = false;

    char name[128];
    std::memset(name, 0, sizeof(name));
    if (m_io.controlDevice(fd, EVIOCGNAME(sizeof(name) - 1), name) >= 0) {
        d->name = QString::fromUtf8(name);
    } else {
        d->name = QStringLiteral("unknown");
    }

    QString axes;
    for (int i = 0; i < 4; ++i) {
        const int code = kAxisCodes[i];
        if (!abs.test(code)) continue;
        if (m_io.controlDevice(fd, EVIOCGABS(code), &d->axes[i].info) >= 0 &&
            d->axes[i].info.maximum > d->axes[i].info.minimum) {
            d->axes[i].present = true;
            // Remember a direction already held at connection without acting on it.
            d->axes[i].state = axisState(d->axes[i].info, 0, d->axes[i].info.value);
            axes += QStringLiteral(" abs%1=%2..%3").arg(code)
                        .arg(d->axes[i].info.minimum).arg(d->axes[i].info.maximum);
        }
    }

    Bits<KEY_CNT> held;
    if (m_io.controlDevice(fd, EVIOCGKEY(sizeof(held.data)), held.data) >= 0) {
        for (int i = 0; i < 4; ++i) {
            // BTN_DPAD_UP, DOWN, LEFT, RIGHT are consecutive in this order.
            d->dpad[i] = held.test(BTN_DPAD_UP + i);
        }
        for (int c = BTN_JOYSTICK; c <= BTN_THUMBR; ++c) {
            const int k = buttonKey(d, c);
            if (k && held.test(c)) {
                Button b = { k, false };
                d->buttons[c] = b;
            }
        }
    }

    m_devices.push_back(d);
    updateDirections(false); // Initial state must not generate a press.
    d->notifier = new QSocketNotifier(fd, QSocketNotifier::Read);
    QObject::connect(d->notifier, &QSocketNotifier::activated, d->notifier,
                     [this, d](int) { readDevice(d); });

    m_lastMessages.remove(path);
    m_log(QStringLiteral("GAMEPAD_CONNECTED path=%1 name='%2'%3")
              .arg(d->path, d->name, axes));
}

void Gamepad::readDevice(Device *d)
{
    input_event events[64];
    for (int batch = 0; batch < 32; ++batch) {
        const ssize_t n = m_io.readDevice(d->fd, events, sizeof(events));
        if (n > 0) {
            const size_t count = static_cast<size_t>(n) / sizeof(input_event);
            for (size_t i = 0; i < count; ++i) {
                processEvent(d, events[i]);
            }
            continue;
        }
        if (n < 0 && errno == EINTR) continue;
        if (n < 0 && (errno == EAGAIN || errno == EWOULDBLOCK)) return;

        const int err = errno;
        const QString reason = n == 0 ? QStringLiteral("eof")
                                      : QString::fromLocal8Bit(std::strerror(err));
        removeDevice(d->path, reason);
        return;
    }
}

void Gamepad::removeDevice(const QString &path, const QString &reason)
{
    for (size_t i = 0; i < m_devices.size(); ++i) {
        Device *d = m_devices[i];
        if (d->path != path) continue;
        const QString savedPath = d->path;
        // Remove first, then recompute directions from the remaining devices.
        releaseDevice(d);
        d->notifier->setEnabled(false);
        d->notifier->deleteLater();
        m_devices.erase(m_devices.begin() + static_cast<std::ptrdiff_t>(i));
        m_io.closeDevice(d->fd);
        m_log(QStringLiteral("GAMEPAD_DISCONNECTED path=%1 name='%2' reason=%3")
                  .arg(savedPath, d->name, reason));
        delete d;
        return;
    }
}

void Gamepad::releaseDevice(Device *d)
{
    for (std::map<int, Button>::iterator it = d->buttons.begin(); it != d->buttons.end(); ++it) {
        if (it->second.forwarded) {
            m_key(it->second.key, false);
        }
    }
    d->buttons.clear();
    for (int i = 0; i < 4; ++i) {
        d->axes[i].state = 0;
        d->dpad[i] = false;
    }
    updateDirections();
}

void Gamepad::suppress()
{
    for (int i = 0; i < 4; ++i) {
        m_forwarded[i] = false;
    }
    for (size_t i = 0; i < m_devices.size(); ++i) {
        Device *d = m_devices[i];
        for (std::map<int, Button>::iterator it = d->buttons.begin(); it != d->buttons.end(); ++it) {
            it->second.forwarded = false;
        }
    }
}

void Gamepad::updateDirections(bool allowPress)
{
    bool current[4] = { false, false, false, false };
    for (size_t j = 0; j < m_devices.size(); ++j) {
        const Device *d = m_devices[j];
        for (int i = 0; i < 4; ++i) {
            if (d->dpad[i]) current[i] = true;
            if (d->axes[i].state != 0) {
                const bool vertical = (i % 2) == 1;
                const int dir = (vertical ? 0 : 2) + (d->axes[i].state > 0 ? 1 : 0);
                current[dir] = true;
            }
        }
    }

    // Send all releases before new presses, including direct direction reversals.
    for (int i = 0; i < 4; ++i) {
        if (!current[i] && m_forwarded[i]) {
            m_forwarded[i] = false;
            if (m_active()) m_key(kDirectionKeys[i], false);
        }
    }
    for (int i = 0; i < 4; ++i) {
        if (allowPress && current[i] && !m_physical[i] && m_active()) {
            m_forwarded[i] = true;
            m_key(kDirectionKeys[i], true);
        }
        m_physical[i] = current[i];
    }
}

void Gamepad::processEvent(Device *d, const input_event &ev)
{
    if (ev.type == EV_SYN) {
        if (ev.code == SYN_DROPPED && !d->dropped) {
            d->dropped = true;
            m_log(QStringLiteral("GAMEPAD_DROPPED path=%1").arg(d->path));
            releaseDevice(d);
        } else if (ev.code == SYN_REPORT && d->dropped) {
            d->dropped = false;
            for (int i = 0; i < 4; ++i) {
                if (d->axes[i].present &&
                    m_io.controlDevice(d->fd, EVIOCGABS(kAxisCodes[i]), &d->axes[i].info) >= 0) {
                    // Suppress a new hop until the axis has returned toward center.
                    const int s = axisState(d->axes[i].info, 0, d->axes[i].info.value);
                    d->axes[i].state = s;
                }
            }
            Bits<KEY_CNT> held;
            if (m_io.controlDevice(d->fd, EVIOCGKEY(sizeof(held.data)), held.data) >= 0) {
                for (int i = 0; i < 4; ++i) d->dpad[i] = held.test(BTN_DPAD_UP + i);
                for (int c = BTN_JOYSTICK; c <= BTN_THUMBR; ++c) {
                    const int k = buttonKey(d, c);
                    if (k && held.test(c)) {
                        Button b = { k, false };
                        d->buttons[c] = b;
                    }
                }
            }
            updateDirections(false);
        }
        return;
    }
    if (d->dropped) return;

    if (ev.type == EV_ABS) {
        for (int i = 0; i < 4; ++i) {
            if (ev.code != kAxisCodes[i] || !d->axes[i].present) continue;
            Axis &a = d->axes[i];
            const int next = axisState(a.info, a.state, ev.value);
            if (next != a.state) {
                a.state = next;
                m_log(QStringLiteral("GAMEPAD_AXIS path=%1 code=%2 value=%3 direction=%4 active=%5")
                          .arg(d->path).arg(ev.code).arg(ev.value).arg(next)
                          .arg(m_active() ? 1 : 0));
                updateDirections();
            }
            return;
        }
        return;
    }

    if (ev.type == EV_KEY) {
        if (ev.value == 2) return; // Kernel auto-repeat.
        if (ev.value != 0 && ev.value != 1) return;
        const bool pressed = ev.value == 1;

        if (ev.code >= BTN_DPAD_UP && ev.code <= BTN_DPAD_RIGHT) {
            const int i = ev.code - BTN_DPAD_UP;
            if (d->dpad[i] != pressed) {
                d->dpad[i] = pressed;
                m_log(QStringLiteral("GAMEPAD_BUTTON path=%1 code=%2 value=%3 active=%4")
                          .arg(d->path).arg(ev.code).arg(ev.value).arg(m_active() ? 1 : 0));
                updateDirections();
            }
            return;
        }

        const int key = buttonKey(d, ev.code);
        if (pressed) {
            std::map<int, Button>::iterator existing = d->buttons.find(ev.code);
            if (existing != d->buttons.end()) return;
            m_log(QStringLiteral("GAMEPAD_BUTTON path=%1 code=%2 value=1 key=%3 active=%4")
                      .arg(d->path).arg(ev.code).arg(key).arg(m_active() ? 1 : 0));
            if (key) {
                const bool forward = m_active();
                Button b = { key, forward };
                d->buttons[ev.code] = b;
                if (forward) m_key(key, true);
            }
        } else {
            std::map<int, Button>::iterator it = d->buttons.find(ev.code);
            if (it != d->buttons.end()) {
                const Button b = it->second;
                d->buttons.erase(it);
                m_log(QStringLiteral("GAMEPAD_BUTTON path=%1 code=%2 value=0 key=%3 active=%4")
                          .arg(d->path).arg(ev.code).arg(key).arg(m_active() ? 1 : 0));
                if (b.forwarded && m_active()) m_key(b.key, false);
            } else if (!key) {
                m_log(QStringLiteral("GAMEPAD_BUTTON path=%1 code=%2 value=0 key=0 active=%3")
                          .arg(d->path).arg(ev.code).arg(m_active() ? 1 : 0));
            }
        }
    }
    // EV_MSC scancodes and other event types are ignored.
}
