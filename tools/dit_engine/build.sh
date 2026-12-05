#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "${SCRIPT_DIR}/../.." && pwd)"
SDCPP_DIR="${SCRIPT_DIR}/src/stable-diffusion.cpp"
BUILD_DIR="${SCRIPT_DIR}/build"

SDK_DIR="${ANDROID_SDK_ROOT:-${ANDROID_HOME:-}}"
if [[ -z "$SDK_DIR" || ! -d "$SDK_DIR" ]]; then
    echo "ERROR: Android SDK not found. Set ANDROID_SDK_ROOT." >&2
    exit 1
fi

NDK_DIR="${ANDROID_NDK_ROOT:-}"
if [[ -z "$NDK_DIR" || ! -d "$NDK_DIR" ]]; then
    NDK_DIR="$(find "${SDK_DIR}/ndk" -maxdepth 1 -mindepth 1 -type d 2>/dev/null | sort -V | tail -n 1)"
fi
if [[ -z "$NDK_DIR" || ! -d "$NDK_DIR" ]]; then
    echo "ERROR: Android NDK not found." >&2
    exit 1
fi

if [[ ! -f "${SDCPP_DIR}/CMakeLists.txt" ]]; then
    echo "ERROR: stable-diffusion.cpp source is missing at ${SDCPP_DIR}." >&2
    exit 1
fi

CMAKE_BIN="cmake"
NINJA_BIN="ninja"
if [[ -d "${SDK_DIR}/cmake" ]]; then
    CMAKE_CANDIDATE="$(find "${SDK_DIR}/cmake" -path "*/bin/cmake" -type f | sort -V | tail -n 1)"
    if [[ -n "$CMAKE_CANDIDATE" && -x "$CMAKE_CANDIDATE" ]]; then
        CMAKE_BIN="$CMAKE_CANDIDATE"
        NINJA_BIN="$(dirname "$CMAKE_BIN")/ninja"
        export PATH="$(dirname "$CMAKE_BIN"):$PATH"
    fi
fi

mkdir -p "$BUILD_DIR"

"$CMAKE_BIN" -B "$BUILD_DIR" -G Ninja \
    -S "$SCRIPT_DIR" \
    -DCMAKE_MAKE_PROGRAM="$NINJA_BIN" \
    -DCMAKE_TOOLCHAIN_FILE="${NDK_DIR}/build/cmake/android.toolchain.cmake" \
    -DANDROID_ABI=arm64-v8a \
    -DANDROID_PLATFORM=android-28 \
    -DCMAKE_BUILD_TYPE=Release \
    -DCMAKE_C_FLAGS="-march=armv8-a -D_GNU_SOURCE" \
    -DCMAKE_CXX_FLAGS="-march=armv8-a -D_GNU_SOURCE" \
    -DHEXAGON_SDK_ROOT="" \
    -DSDCPP_DIR="$SDCPP_DIR" \
    -DGGML_HEXAGON=OFF

"$CMAKE_BIN" --build "$BUILD_DIR" --target dit_engine -j"$(nproc)"

JNI_DEST="${PROJECT_ROOT}/image/src/main/jniLibs/arm64-v8a"
mkdir -p "$JNI_DEST"

if [[ ! -f "${JNI_DEST}/libdit_engine.so" ]]; then
    echo "ERROR: libdit_engine.so was not produced." >&2
    exit 1
fi

echo "Native DiT engine built without Hexagon DSP."
