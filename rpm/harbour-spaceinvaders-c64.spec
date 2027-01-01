# QML game plus a small compiled aarch64 launcher that reads Bluetooth/USB
# gamepads from evdev, so the package is aarch64 rather than noarch.
# Build with ./build.sh

%define _binary_payload w9.gzdio
%define _source_payload w9.gzdio
%define _build_id_links none
%define __os_install_post %{nil}
# rpm >= 6 stamps rpmlib(LargeFiles), which Sailfish's rpm 4.x cannot provide
# and the phone then refuses the package with a generic install error.
# Building in format-4 mode keeps the classic rpmlib deps the device accepts.
%define _rpmformat 4

Name:       harbour-spaceinvaders-c64
Summary:    Retro C64-style Space Invaders
Version:    1.0.4
Release:    1
License:    MIT and OFL-1.1
URL:        https://github.com/Myrcurial/harbour-spaceinvaders-c64
AutoReqProv: no
Requires:   sailfishsilica-qt5 >= 0.10.9
Requires:   libsailfishapp >= 1.0.2
Requires:   nemo-qml-plugin-configuration-qt5
Requires:   qt5-qtdeclarative-import-multimedia
Requires:   libkeepalive >= 1.8

%description
Space Invaders with an 8-bit home computer look and keypad controls for the
Commodore Callback 8020. March-and-drop invaders accelerate as you destroy
them; bunkers erode in chunks and a UFO pays a bonus. Supports
Bluetooth/USB gamepad controls and keeps the screen on while a game is in
progress.

%install
mkdir -p %{buildroot}%{_bindir}
install -m 755 %{_bindir_staging} %{buildroot}%{_bindir}/%{name}
mkdir -p %{buildroot}%{_datadir}/%{name}
cp -r %{_srcdir}/qml %{buildroot}%{_datadir}/%{name}/qml
mkdir -p %{buildroot}%{_datadir}/applications
install -m 644 %{_srcdir}/%{name}.desktop %{buildroot}%{_datadir}/applications/%{name}.desktop
for size in 86 108 128 172; do
    mkdir -p %{buildroot}%{_datadir}/icons/hicolor/${size}x${size}/apps
    install -m 644 %{_srcdir}/icons/$size.png \
        %{buildroot}%{_datadir}/icons/hicolor/${size}x${size}/apps/%{name}.png
done

%files
%defattr(644,root,root,755)
%attr(755,root,root) %{_bindir}/%{name}
%{_datadir}/%{name}
%{_datadir}/applications/%{name}.desktop
%{_datadir}/icons/hicolor/*/apps/%{name}.png
