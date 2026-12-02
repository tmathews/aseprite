#!/usr/bin/env bash
# Builds Aseprite's Skia (aseprite-m124) with Vulkan and without OpenGL
# for this fork's GPU acceleration on Wayland.
#
# Usage: build-skia-vulkan.sh [DIR]   (default: ./deps)
# Then configure Aseprite with:
#   -DSKIA_DIR=DIR/skia-src -DSKIA_LIBRARY_DIR=DIR/skia-src/out/Release-x64
set -e
D=$(realpath "${1:-deps}")
mkdir -p "$D"
cd "$D"
if [ ! -d skia-src ]; then
  git clone --depth 1 -b aseprite-m124 https://github.com/aseprite/skia.git skia-src
fi
cd skia-src
python3 tools/git-sync-deps
python3 bin/fetch-gn

# clang >= 20 removed __builtin_ia32_vcvtph2ps256/vcvtps2ph256 used by
# this version of skcms; use the equivalent intrinsics.
sed -i \
  -e 's|typedef int16_t __attribute__((vector_size(16))) I16;||' \
  -e 's|return __builtin_ia32_vcvtph2ps256((I16)half);|return (F)_mm256_cvtph_ps((__m128i)half);|' \
  -e 's|return (U16)__builtin_ia32_vcvtps2ph256(f, |return (U16)_mm256_cvtps_ph((__m256)f, |' \
  modules/skcms/src/Transform_inl.h
bin/gn gen out/Release-x64 --args='is_debug=false is_official_build=true skia_use_system_expat=false skia_use_system_icu=false skia_use_system_libjpeg_turbo=false skia_use_system_libpng=false skia_use_system_libwebp=false skia_use_system_zlib=false skia_use_freetype=true skia_use_harfbuzz=true skia_pdf_subset_harfbuzz=true skia_use_system_freetype2=false skia_use_system_harfbuzz=false skia_enable_pdf=false skia_use_vulkan=true skia_use_gl=false cc="clang" cxx="clang++"'
ninja -C out/Release-x64 skia modules
echo BUILD-OK
