#!/bin/sh

set -eu

ARCH=$(uname -m)

echo "Installing package dependencies..."
echo "---------------------------------------------------------------"
pacman -Syu --noconfirm \
	base-devel             \
	ca-certificates-mozilla \
	desktop-file-utils     \
	ffmpeg                 \
	git                    \
	hicolor-icon-theme     \
	python                 \
	python-pip             \
	python-setuptools      \
	pyside6                \
	shiboken6

echo "Installing debloated packages..."
echo "---------------------------------------------------------------"
get-debloated-pkgs --add-common --prefer-nano

echo "Building Media Downloader from source..."
echo "---------------------------------------------------------------"
git clone --depth 1 --branch v6.0.2 https://github.com/markop404/media-downloader.git ./media-downloader
(
	cd ./media-downloader

	echo "6.0.2" > ~/version

	install -Dm644 resources/linux/com.markopejic.downloader.desktop \
		/usr/share/applications/com.markopejic.downloader.desktop
	install -Dm644 resources/linux/com.markopejic.downloader.metainfo.xml \
		/usr/share/metainfo/com.markopejic.downloader.metainfo.xml
	install -Dm644 resources/icon.svg \
		/usr/share/icons/hicolor/scalable/apps/com.markopejic.downloader.svg
	install -Dm644 resources/icon.png \
		/usr/share/icons/hicolor/512x512/apps/com.markopejic.downloader.png

	# Install the app and its pinned Python dependencies (including yt-dlp,
	# deno, curl-cffi and PGPym) into /usr so quick-sharun can bundle them.
	# PySide6 comes from the system package on Linux via the upstream marker.
	python -m pip install \
		--break-system-packages \
		--no-cache-dir \
		--no-build-isolation \
		--prefix=/usr \
		.
)

update-desktop-database -q /usr/share/applications || true
