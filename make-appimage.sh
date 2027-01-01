#!/bin/sh

set -eu

ARCH=$(uname -m)
export ARCH
export OUTPATH=./dist
export ADD_HOOKS="self-updater.hook"
export UPINFO="gh-releases-zsync|${GITHUB_REPOSITORY%/*}|${GITHUB_REPOSITORY#*/}|latest|*$ARCH.AppImage.zsync"
export DEPLOY_PYTHON=1
export STRACE_BINARY="winboat xfreerdp3 podman crun conmon catatonit netavark aardvark-dns rootlessport curl podman-compose"

# Deploy dependencies
quick-sharun \
	./AppDir/bin/*               \
	/usr/bin/catatonit           \
	/usr/bin/conmon              \
	/usr/bin/crun                \
	/usr/bin/curl                \
	/usr/bin/fuser               \
	/usr/bin/lscpu               \
	/usr/bin/lsusb               \
	/usr/bin/passt               \
	/usr/bin/pasta               \
	/usr/bin/podman              \
	/usr/bin/podman-compose      \
	/usr/bin/xfreerdp3           \
	/usr/lib/podman/aardvark-dns \
	/usr/lib/podman/netavark     \
	/usr/lib/podman/rootlessport \
	/usr/share/containers

# catatonit runs as pid 1 inside the container, which cannot read the
# appimage mount point, so the hook copies it outside the mount at runtime
if ! file AppDir/shared/bin/catatonit | grep -q 'statically linked'; then
	>&2 echo "catatonit must be a static binary!"
	exit 1
fi

# Additional changes can be done in between here

# Turn AppDir into AppImage
quick-sharun --make-appimage

# Test the app for 12 seconds, if the test fails due to the app
# having issues running in the CI use --simple-test instead
quick-sharun --test ./dist/*.AppImage
