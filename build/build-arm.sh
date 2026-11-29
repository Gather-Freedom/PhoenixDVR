#!/bin/sh
# Build on a Linux host with gcc and the ARM/glibc hard-float cross toolchain.
set -eu
repo=$(cd "$(dirname "$0")/.." && pwd)
runtime=${VENDOR_RUNTIME:?Set VENDOR_RUNTIME to the matching harvested chroot}
runtime=$(cd "$runtime" && pwd)
out=${OUT_DIR:-$repo/dist}
command -v arm-linux-gnueabihf-gcc >/dev/null
command -v arm-linux-gnueabihf-objcopy >/dev/null
command -v gcc >/dev/null
python3 -B "$repo/tests/run-python.py"
work=$(mktemp -d "${TMPDIR:-/tmp}/phoenix-build.XXXXXX")
trap 'rm -rf "$work"' EXIT
mkdir -p "$work/player" "$work/tuner-manager" "$work/wifi" "$out"
cp "$repo"/source/player/*.c "$repo"/source/player/*.h "$repo/source/player/build-mkindex.sh" "$work/player/"
cp "$repo"/source/tuner-manager/*.c "$repo"/source/tuner-manager/*.h "$repo/source/tuner-manager/build.sh" "$repo/source/tuner-manager/test.sh" "$work/tuner-manager/"
ARM_RELOCATIONS_LD="$repo/build/arm-relocations.ld" VENDOR_RUNTIME=$runtime sh "$work/player/build-mkindex.sh"
sh "$work/tuner-manager/test.sh"
cp "$repo/source/wifi/wifi-dma.c" "$repo/source/wifi/build.sh" "$work/wifi/"
ARM_RELOCATIONS_LD="$repo/build/arm-relocations.ld" VENDOR_RUNTIME=$runtime sh "$work/wifi/build.sh"
ARM_RELOCATIONS_LD="$repo/build/arm-relocations.ld" VENDOR_RUNTIME=$runtime sh "$work/tuner-manager/build.sh"
cp "$work/player/mkindex" "$work/player/phoenix-player" "$work/player/player-controls.so" "$work/player/player-status.so" "$work/player/player-livefile.so" "$work/tuner-manager/tuner-manager" "$work/wifi/wifi-dma" "$out/"
for component in mkindex phoenix-player player-controls.so player-status.so player-livefile.so tuner-manager wifi-dma; do
 arm-linux-gnueabihf-objcopy --remove-section .comment "$out/$component"
done
python3 -B "$repo/tools/verify-arm.py" --vendor-runtime "$runtime" --dist "$out" --report "$out/verification.json"
python3 -B "$repo/tools/record-native-build.py" --dist "$out" --output "$out/native-source-lock.json"
(cd "$out" && sha256sum mkindex phoenix-player player-controls.so player-status.so player-livefile.so tuner-manager wifi-dma > SHA256SUMS)
echo "ARM_BUILD_VERIFIED $out"
