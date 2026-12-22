#!/bin/sh

set -eu

ARCH=$(uname -m)
VERSION=$(cat ~/version)
export ARCH VERSION
export OUTPATH=./dist
export ADD_HOOKS="self-updater.hook"
export UPINFO="gh-releases-zsync|${GITHUB_REPOSITORY%/*}|${GITHUB_REPOSITORY#*/}|latest|*$ARCH.AppImage.zsync"
export ICON=/usr/share/icons/hicolor/scalable/apps/com.markopejic.downloader.svg
export DESKTOP=/usr/share/applications/com.markopejic.downloader.desktop
export DEPLOY_PYTHON=1
export DEPLOY_QT=1
export QT_DIR=qt6
# Do not bundle GPU/Mesa drivers. quick-sharun ships zero drivers and forwards
# OpenGL/EGL/GLES plus dlopened drivers to the host stack via cross-libc-dlopen.
export USE_HOST_DRIVERS=1
export STARTUPWMCLASS=com.markopejic.downloader

PY_BIN=$(command -v python)
PY_SITE=$("$PY_BIN" -c 'import sysconfig; print(sysconfig.get_path("purelib"))')
PY_STDLIB=$("$PY_BIN" -c 'import sysconfig; print(sysconfig.get_path("platstdlib"))')

# Deploy dependencies. media-downloader is a Python/PySide6 application, so
# besides the launcher, ffmpeg/ffprobe and deno (the yt-dlp JS runtime), also
# pass the Qt/PySide6 libraries and native Python extension modules explicitly.
# Their shared-library dependencies are otherwise missed by ldd and strace.
set -- /usr/bin/media-downloader \
       /usr/bin/deno \
       /usr/bin/ffmpeg \
       /usr/bin/ffprobe \
       /usr/lib/libQt6Core.so* \
       /usr/lib/libQt6Gui.so* \
       /usr/lib/libQt6Widgets.so* \
       /usr/lib/libQt6Network.so* \
       /usr/lib/libpyside6.abi3.so* \
       /usr/lib/libshiboken6.abi3.so*

for f in \
	"$PY_SITE"/PySide6/QtCore.abi3.so \
	"$PY_SITE"/PySide6/QtGui.abi3.so \
	"$PY_SITE"/PySide6/QtWidgets.abi3.so \
	"$PY_SITE"/PySide6/QtNetwork.abi3.so \
	"$PY_SITE"/shiboken6/Shiboken.abi3.so \
	"$PY_STDLIB"/lib-dynload/_ssl*.so \
	"$PY_STDLIB"/lib-dynload/_hashlib*.so \
	"$PY_SITE"/_cffi_backend*.so \
	"$PY_SITE"/_brotli*.so \
	"$PY_SITE"/brotli/*.so \
	"$PY_SITE"/websockets/*.so \
	"$PY_SITE"/curl_cffi/*.so \
	"$PY_SITE"/curl_cffi.libs/*.so* \
	"$PY_SITE"/cryptography/hazmat/bindings/*.so \
	"$PY_SITE"/cryptography.libs/*.so*
do
	if [ -e "$f" ]; then
		set -- "$@" "$f"
	fi
done

quick-sharun "$@"

PY_LIB_DEPLOYED=$(echo ./AppDir/lib/python3.*)
SITE_DEPLOYED="$PY_LIB_DEPLOYED/site-packages"

# media-downloader only imports QtCore, QtGui, QtWidgets and QtNetwork from
# PySide6. Drop the other bindings and all type stubs to save a lot of space.
for f in "$SITE_DEPLOYED"/PySide6/Qt*.abi3.so; do
	case "${f##*/}" in
		QtCore.abi3.so|QtGui.abi3.so|QtWidgets.abi3.so|QtNetwork.abi3.so) ;;
		*) rm -f "$f" ;;
	esac
done
find "$SITE_DEPLOYED/PySide6" "$SITE_DEPLOYED/shiboken6" -type f -name '*.pyi' -delete

# Trim build-only tooling and unused stdlib modules from the bundled Python.
# Package metadata (dist-info) is kept because yt_dlp checks its own version.
rm -rf "$PY_LIB_DEPLOYED"/ensurepip "$PY_LIB_DEPLOYED"/tkinter
rm -rf "$SITE_DEPLOYED"/pip \
       "$SITE_DEPLOYED"/pip-*.dist-info \
       "$SITE_DEPLOYED"/setuptools \
       "$SITE_DEPLOYED"/setuptools-*.dist-info \
       "$SITE_DEPLOYED"/pkg_resources \
       "$SITE_DEPLOYED"/pkg_resources-*.dist-info \
       "$SITE_DEPLOYED"/wheel \
       "$SITE_DEPLOYED"/wheel-*.dist-info \
       "$SITE_DEPLOYED"/_distutils_hack \
       "$SITE_DEPLOYED"/distutils-precedence.pth

# Include appstream metadata so the About dialog can read it
mkdir -p ./AppDir/share/metainfo
cp /usr/share/metainfo/com.markopejic.downloader.metainfo.xml ./AppDir/share/metainfo/

# Sanity checks
test -x ./AppDir/bin/media-downloader
head -n 1 ./AppDir/bin/media-downloader | grep -q '^#!/usr/bin/env python'
test -x ./AppDir/bin/deno
test -x ./AppDir/bin/ffmpeg
test -x ./AppDir/bin/ffprobe
test -x ./AppDir/bin/python3
ls ./AppDir/lib/libQt6Core.so* >/dev/null
ls ./AppDir/lib/libQt6Gui.so* >/dev/null
ls ./AppDir/lib/libQt6Widgets.so* >/dev/null
ls ./AppDir/lib/libQt6Network.so* >/dev/null
ls ./AppDir/lib/libpyside6.abi3.so* >/dev/null
ls ./AppDir/lib/libshiboken6.abi3.so* >/dev/null
ls ./AppDir/lib/libssl.so* >/dev/null
ls ./AppDir/lib/libcrypto.so* >/dev/null
find ./AppDir -name 'libqxcb.so' | grep -q .
test -f "$SITE_DEPLOYED/PySide6/QtCore.abi3.so"
test -f "$SITE_DEPLOYED/PySide6/QtGui.abi3.so"
test -f "$SITE_DEPLOYED/PySide6/QtWidgets.abi3.so"
test -f "$SITE_DEPLOYED/PySide6/QtNetwork.abi3.so"
test -f "$SITE_DEPLOYED/shiboken6/Shiboken.abi3.so"
test -f "$SITE_DEPLOYED/shiboken6/__init__.py"
! test -e "$SITE_DEPLOYED/PySide6/QtQuick.abi3.so"
! test -e "$SITE_DEPLOYED/PySide6/QtMultimedia.abi3.so"
! test -e "$SITE_DEPLOYED/PySide6/QtCore.pyi"
ls "$PY_LIB_DEPLOYED"/lib-dynload/_ssl*.so >/dev/null
ls "$PY_LIB_DEPLOYED"/lib-dynload/_hashlib*.so >/dev/null
test -d "$SITE_DEPLOYED/yt_dlp"
test -d "$SITE_DEPLOYED/yt_dlp_ejs"
test -d "$SITE_DEPLOYED/requests"
test -d "$SITE_DEPLOYED/pgpy"
test -d "$SITE_DEPLOYED/packaging"
test -d "$SITE_DEPLOYED/curl_cffi"
test -d "$SITE_DEPLOYED/Cryptodome"
! test -d "$SITE_DEPLOYED/pip"
! test -d "$SITE_DEPLOYED/setuptools"
! test -d "$SITE_DEPLOYED/wheel"
test -f ./AppDir/share/metainfo/com.markopejic.downloader.metainfo.xml
grep -q '^StartupWMClass=com.markopejic.downloader' ./AppDir/*.desktop

# Turn AppDir into AppImage
quick-sharun --make-appimage

# Test the final app
quick-sharun --test ./dist/*.AppImage
