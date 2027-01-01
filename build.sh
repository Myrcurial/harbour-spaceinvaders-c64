#!/usr/bin/env bash
# Cross-builds the aarch64 launcher and packages
# dist/harbour-spaceinvaders-c64-<version>-<release>.aarch64.rpm.
# Uses aarch64-linux-gnu-g++, the Sailfish sysroot ($SYSROOT), and the sysroot's
# moc run under qemu-aarch64.
set -euo pipefail

SYSROOT="${SYSROOT:-/workspace/sfos-sdk-sysroot}"
SRCDIR="$(cd "$(dirname "$0")" && pwd)"
NAME=harbour-spaceinvaders-c64
VERSION="$(awk '/^Version:/ {print $2}' "$SRCDIR/rpm/$NAME.spec")"
RELEASE="$(awk '/^Release:/ {print $2}' "$SRCDIR/rpm/$NAME.spec")"

BUILDDIR="/tmp/$NAME-build"
RPMTOP="/tmp/$NAME-rpmbuild"
rm -rf "$BUILDDIR" "$RPMTOP"
mkdir -p "$BUILDDIR" "$RPMTOP" "$SRCDIR/dist"

CXX="aarch64-linux-gnu-g++"
MOC_QEMU="env QEMU_LD_PREFIX=$SYSROOT qemu-aarch64 $SYSROOT/usr/lib64/qt5/bin/moc"

CXXFLAGS=(
  "--sysroot=$SYSROOT"
  "-std=c++11"
  "-O2"
  "-Wall"
  "-Wextra"
  "-fPIE"
  "-fPIC"
  "-DQT_NO_DEBUG"
  "-DAPP_VERSION=\"$VERSION\""
  "-I$SRCDIR/src"
  "-isystem" "$SYSROOT/usr/include/sailfishapp"
  "-isystem" "$SYSROOT/usr/include/qt5"
  "-isystem" "$SYSROOT/usr/include/qt5/QtQuick"
  "-isystem" "$SYSROOT/usr/include/qt5/QtQml"
  "-isystem" "$SYSROOT/usr/include/qt5/QtGui"
  "-isystem" "$SYSROOT/usr/include/qt5/QtCore"
  "-isystem" "$SYSROOT/usr/include/qt5/QtDBus"
)

echo "=== Running Qt5 moc ==="
$MOC_QEMU -DQT_NO_DEBUG -I"$SRCDIR/src" -I"$SYSROOT/usr/include/qt5" \
  -I"$SYSROOT/usr/include/qt5/QtCore" \
  "$SRCDIR/src/GamepadBridge.h" -o "$BUILDDIR/moc_GamepadBridge.cpp"

echo "=== Compiling C++ sources ==="
for src in "$SRCDIR/src/main.cpp" "$SRCDIR/src/GamepadBridge.cpp" "$SRCDIR/src/Gamepad.cpp" \
           "$BUILDDIR/moc_GamepadBridge.cpp"; do
  echo "  CXX $(basename "$src")"
  "$CXX" "${CXXFLAGS[@]}" -c "$src" -o "$BUILDDIR/$(basename "$src" .cpp).o"
done

echo "=== Linking $NAME (aarch64 PIE + -rdynamic for silica-qt5 booster) ==="
"$CXX" --sysroot="$SYSROOT" -fPIE -pie -rdynamic -Wl,-O1 -Wl,--as-needed \
  "$BUILDDIR"/*.o \
  -L"$SYSROOT/usr/lib64" \
  -lsailfishapp -lQt5Quick -lQt5Qml -lQt5Gui -lQt5DBus -lQt5Core \
  -Wl,-rpath-link,"$SYSROOT/usr/lib64" \
  -o "$BUILDDIR/$NAME"
aarch64-linux-gnu-strip --strip-unneeded "$BUILDDIR/$NAME"

echo "=== Building aarch64 RPM ==="
# Payload/format guards: gzip payload, rpm format 4, and a
# linux OS header so Sailfish's package manager accepts the file.
rpmbuild -bb --target aarch64-linux \
    --define "_topdir $RPMTOP" --define "_srcdir $SRCDIR" \
    --define "_bindir_staging $BUILDDIR/$NAME" \
    --define "_tmppath $RPMTOP" --define "_dbpath $RPMTOP/db" \
    --define "_prefix /usr" --define "_datadir /usr/share" --define "_bindir /usr/bin" \
    "$SRCDIR/rpm/$NAME.spec"
built="$(ls "$RPMTOP"/RPMS/aarch64/*.rpm)"
cp "$built" "$SRCDIR/dist/"
osarch="$(rpm -qp --qf '%{OS} %{ARCH}' "$SRCDIR/dist/$(basename "$built")")"
if [ "$osarch" != "linux aarch64" ]; then
    echo "ERROR: $(basename "$built") reports OS/ARCH '$osarch'; expected 'linux aarch64'" >&2
    exit 1
fi
ls -l "$SRCDIR/dist"
