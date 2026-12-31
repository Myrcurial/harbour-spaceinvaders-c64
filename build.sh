#!/bin/sh
# Builds dist/harbour-spaceinvaders-c64-<version>-<release>.noarch.rpm (needs rpmbuild).
set -e
cd "$(dirname "$0")"
top="$(mktemp -d)"
# --target noarch-linux pins the RPM header OS to linux. A bare "noarch"
# target inherits the build host's OS (darwin on macOS), and Sailfish's
# package manager rejects the result with "intended for a different operating
# system" before it ever inspects dependencies.
rpmbuild -bb --target noarch-linux \
    --define "_topdir $top" --define "_srcdir $PWD" \
    --define "_tmppath $top" --define "_dbpath $top/db" \
    --define "_prefix /usr" --define "_datadir /usr/share" \
    rpm/harbour-spaceinvaders-c64.spec
mkdir -p dist
built="$(ls "$top"/RPMS/noarch/*.rpm)"
cp "$built" dist/
rm -rf "$top"
# Guard: the header must read back as linux/noarch or the device will reject it.
osarch="$(rpm -qp --qf '%{OS} %{ARCH}' "dist/$(basename "$built")")"
if [ "$osarch" != "linux noarch" ]; then
    echo "ERROR: $(basename "$built") reports OS/ARCH '$osarch'; expected 'linux noarch'" >&2
    exit 1
fi
ls -l dist