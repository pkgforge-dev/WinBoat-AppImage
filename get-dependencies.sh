#!/bin/sh

set -eu

ARCH=$(uname -m)

echo "Installing package dependencies..."
echo "---------------------------------------------------------------"
pacman -Syu --noconfirm \
	alsa-lib        \
	autoconf        \
	automake        \
	btrfs-progs     \
	crun            \
	curl            \
	freerdp         \
	go              \
	go-md2man       \
	gpgme           \
	gtk3            \
	libtool         \
	nss             \
	passt           \
	podman          \
	podman-compose  \
	psmisc          \
	shadow          \
	sqlite          \
	systemd         \
	usbutils        \
	util-linux

echo "Installing debloated packages..."
echo "---------------------------------------------------------------"
get-debloated-pkgs --add-common --prefer-nano

# Arch enables journald, nftables and overlay in containers.conf, let podman
# detect them at runtime
rm -f /usr/share/containers/containers.conf.d/00-containers-arch.conf \
	/usr/share/containers/storage.conf.d/00-storage-arch.conf \
	/usr/share/containers/storage.rootful.conf.d/00-storage-arch-rootful.conf \
	/usr/share/containers/storage.rootless.conf.d/00-storage-arch-rootless.conf

# Comment this out if you need an AUR package
#make-aur-package PACKAGENAME

# If the application needs to be manually built that has to be done down here
echo "Getting winboat..."
echo "---------------------------------------------------------------"
DEB_LINK=$(wget -qO- https://api.github.com/repos/winboat-org/winboat/releases/latest \
	| sed 's/[()",{} ]/\n/g' | grep -o -m 1 "https.*amd64\.deb")

echo "$DEB_LINK" | awk -F'/' '{sub(/^v/, "", $(NF-1)); print $(NF-1); exit}' > ~/version

wget --retry-connrefused --tries=30 "$DEB_LINK" -O /tmp/winboat.deb
ar xvf /tmp/winboat.deb
tar -xf ./data.tar.*
rm -f ./control.tar.* ./data.tar.* ./debian-binary /tmp/winboat.deb

mkdir -p ./AppDir/bin
cp -r ./opt/winboat/. ./AppDir/bin
cp -v ./usr/share/applications/winboat.desktop ./AppDir
cp -v ./usr/share/icons/hicolor/scalable/apps/winboat.svg ./AppDir
rm -rf ./opt ./usr

echo "Building crun..."
echo "---------------------------------------------------------------"
git clone https://github.com/containers/crun ./crun && (
	cd ./crun

	# crun still ships v0.3-style tags, which sort above 1.32 with v:refname
	git fetch --tags origin
	CRUN_TAG=$(git tag --sort=-v:refname | grep -E '^[0-9]+\.' | head -1)
	git checkout "$CRUN_TAG"
	git submodule update --init --recursive

	git apply -p1 ../patches/0001-crun-pids-limit-without-cgroups.patch
	./autogen.sh
	./configure --disable-static --disable-criu --enable-embedded-blake3
	make -j"$(nproc)"
	cp -f ./crun /usr/bin/crun
	chmod +x /usr/bin/crun
)

echo "Building podman..."
echo "---------------------------------------------------------------"
git clone https://github.com/containers/podman ./podman-src && (
	cd ./podman-src

	git fetch --tags origin
	PODMAN_TAG=$(git tag --sort=-v:refname | grep -Evi 'rc|alpha' | head -1)
	git checkout "$PODMAN_TAG"

	git apply -p1 ../patches/0002-podman-prefer-bundled-helpers.patch

	# the flags of the distribution build, and the tags that matter for it: a
	# missing one is silent, and seccomp, sqlite or systemd cannot be dropped
	make GOFLAGS="-buildmode=pie -mod=vendor" \
		EXTRA_LDFLAGS="-linkmode=external" \
		PREFIX=/usr podman
	cp -f ./bin/podman /usr/bin/podman
	chmod +x /usr/bin/podman
)

# if you also have to make nightly releases check for DEVEL_RELEASE = 1
#
# if [ "${DEVEL_RELEASE-}" = 1 ]; then
# 	nightly build steps
# else
# 	regular build steps
# fi

# Note that when building manually, you want to output the version of the
# application to a ~/version file and remove VERSION from make-appimage.sh
