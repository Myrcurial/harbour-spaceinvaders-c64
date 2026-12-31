#!/bin/sh
# Builds dist/harbour-spaceinvaders-c64-<version>-<release>.noarch.rpm (needs rpmbuild).
set -e
cd "$(dirname "$0")"
top="$(mktemp -d)"
rpmbuild -bb --target noarch \
    --define "_topdir $top" --define "_srcdir $PWD" \
    --define "_tmppath $top" --define "_dbpath $top/db" \
    --define "_prefix /usr" --define "_datadir /usr/share" \
    rpm/harbour-spaceinvaders-c64.spec
mkdir -p dist
cp "$top"/RPMS/noarch/*.rpm dist/
rm -rf "$top"
ls -l dist