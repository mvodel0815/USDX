#!/usr/bin/env bash
# Baut alle DLLs für das Windows-Paket aus den Originalquellen (Versionen und Umfang wie dists/windows/tasks.sh).
# Aufruf: dlls.sh ARBEITSORDNER   → Ergebnis in ARBEITSORDNER/dlls. Dauer etwa 20 Minuten bei zwei Kernen.
# Nötig: g++-mingw-w64-x86-64-posix libz-mingw-w64-dev cmake ninja-build meson nasm pkg-config npm git
# Abweichungen vom Original: alles statisch gegen die GCC-Laufzeit, OpenCV steckt vollständig in opencvwrapper.dll.
set -euo pipefail
U=$(cd "$(dirname "$0")/../.." && pwd); W=$(mkdir -p "${1:?Arbeitsordner}" && cd "$1" && pwd); P=$W/prefix; X=x86_64-w64-mingw32; cd "$W"
hole() { [ -d "$3" ] || git -c advice.detachedHead=false clone -q --depth 1 -b "$2" "https://github.com/$1" "$3"; }
hole libsdl-org/SDL release-2.32.10 sdl2; hole libsdl-org/SDL_image release-2.8.12 sdl2_image; hole freetype/freetype VER-2-14-3 freetype
hole videolan/dav1d 1.5.4 dav1d; hole FFmpeg/nv-codec-headers n12.1.14.0 nvh; hole FFmpeg/FFmpeg n9.0.2 ffmpeg
hole lua/lua v5.5.1 lua; hole opencv/opencv 4.13.0 opencv; hole projectM-visualizer/projectm-eval v1.0.6 projectm-eval
if [ ! -d projectm ]; then   # Stand von tasks.sh, kein Etikett
  git init -q projectm; git -C projectm fetch -q --depth 1 https://github.com/projectM-visualizer/projectm 4d2849333b63235a6af4d1f02508a97529d96dc7
  git -C projectm -c advice.detachedHead=false checkout -q FETCH_HEAD; rm -rf projectm/vendor/projectm-eval; cp -r projectm-eval projectm/vendor/projectm-eval
fi
[ -d sqlite ] || { mkdir sqlite; (cd sqlite; npm pack -s better-sqlite3 >/dev/null; tar xzf better-sqlite3-*.tgz --strip-components=3 package/deps/sqlite3); }   # enthält die amtliche Quelldatei sqlite3.c
(cd sdl2_image; git apply "$U/dists/windows/sdl2_image-1-no-webp-anim.patch" 2>/dev/null || true; git submodule update -q --init --depth 1 external/jpeg external/libpng external/libtiff external/libwebp external/zlib)
cat > mingw.cmake <<T
set(CMAKE_SYSTEM_NAME Windows)
set(CMAKE_SYSTEM_PROCESSOR AMD64)
set(CMAKE_C_COMPILER $X-gcc-posix)
set(CMAKE_CXX_COMPILER $X-g++-posix)
set(CMAKE_RC_COMPILER $X-windres)
set(CMAKE_FIND_ROOT_PATH /usr/$X $P)
set(CMAKE_FIND_ROOT_PATH_MODE_PROGRAM NEVER)
set(CMAKE_FIND_ROOT_PATH_MODE_LIBRARY ONLY)
set(CMAKE_FIND_ROOT_PATH_MODE_INCLUDE ONLY)
set(CMAKE_SHARED_LINKER_FLAGS "-static -static-libgcc -static-libstdc++")
T
printf "[binaries]\nc = '$X-gcc-posix'\ncpp = '$X-g++-posix'\nar = '$X-ar'\nstrip = '$X-strip'\nwindres = '$X-windres'\n[host_machine]\nsystem = 'windows'\ncpu_family = 'x86_64'\ncpu = 'x86_64'\nendian = 'little'\n" > kreuz.ini
bau() { local q=$1; shift; cmake -S "$q" -B "b-$q" -G Ninja -DCMAKE_TOOLCHAIN_FILE="$W/mingw.cmake" -DCMAKE_BUILD_TYPE=Release -DBUILD_SHARED_LIBS=ON -DCMAKE_INSTALL_PREFIX="$P" "$@"; ninja -C "b-$q" install; }
bau freetype -DFT_DISABLE_HARFBUZZ=ON -DFT_DISABLE_BROTLI=ON -DFT_DISABLE_PNG=ON -DFT_DISABLE_BZIP2=ON -DFT_DISABLE_ZLIB=ON
bau sdl2 -DSDL2_DISABLE_SDL2MAIN=ON -DSDL_TEST=OFF
bau sdl2_image -DSDL2_DIR="$P/lib/cmake/SDL2" -DSDL2IMAGE_VENDORED=ON -DSDL2IMAGE_BACKEND_STB=OFF -DSDL2IMAGE_DEPS_SHARED=OFF -DSDL2IMAGE_JPG_SHARED=OFF -DSDL2IMAGE_PNG_SHARED=OFF \
  -DSDL2IMAGE_TIF=ON -DSDL2IMAGE_TIF_SHARED=OFF -DSDL2IMAGE_WEBP=ON -DSDL2IMAGE_WEBP_SHARED=OFF -DSDL2IMAGE_AVIF=OFF -DSDL2IMAGE_JXL=OFF -DSDL2IMAGE_SAMPLES=OFF
bau projectm -DENABLE_PLAYLIST=OFF
bau opencv -DBUILD_SHARED_LIBS=OFF -DBUILD_LIST=core,imgproc,imgcodecs,videoio -DWITH_FFMPEG=OFF -DWITH_GSTREAMER=OFF -DWITH_GTK=OFF -DWITH_QT=OFF -DWITH_OPENGL=OFF -DWITH_LAPACK=OFF -DWITH_EIGEN=OFF \
  -DWITH_OPENBLAS=OFF -DWITH_IPP=OFF -DWITH_ITT=OFF -DWITH_DSHOW=ON -DWITH_MSMF=OFF -DWITH_OBSENSOR=OFF -DWITH_PROTOBUF=OFF -DWITH_ADE=OFF -DWITH_QUIRC=OFF -DWITH_JPEG=ON -DBUILD_JPEG=ON -DWITH_PNG=OFF \
  -DWITH_TIFF=OFF -DWITH_WEBP=OFF -DWITH_AVIF=OFF -DWITH_JASPER=OFF -DWITH_OPENJPEG=OFF -DWITH_OPENEXR=OFF -DBUILD_ZLIB=ON -DWITH_IMGCODEC_HDR=OFF -DWITH_IMGCODEC_SUNRASTER=OFF -DWITH_IMGCODEC_PXM=OFF \
  -DWITH_IMGCODEC_PFM=OFF -DBUILD_TESTS=OFF -DBUILD_PERF_TESTS=OFF -DBUILD_EXAMPLES=OFF -DBUILD_opencv_apps=OFF -DBUILD_JAVA=OFF -DCV_TRACE=OFF -DENABLE_PRECOMPILED_HEADERS=OFF
[ -d b-dav1d ] || meson setup --cross-file kreuz.ini --prefix "$P" --libdir lib -Ddefault_library=static -Denable_tools=false -Denable_tests=false --buildtype release b-dav1d dav1d
ninja -C b-dav1d install; make -C nvh PREFIX="$P" install; mkdir -p b-ffmpeg
(cd b-ffmpeg; PKG_CONFIG_LIBDIR=$P/lib/pkgconfig ../ffmpeg/configure --prefix="$P" --arch=x86_64 --target-os=mingw32 --enable-cross-compile --cross-prefix=$X- --cc=$X-gcc-posix --cxx=$X-g++-posix \
  --pkg-config=pkg-config --pkg-config-flags=--static --disable-static --enable-shared --disable-avfilter --disable-avdevice --x86asmexe=nasm --disable-debug --disable-pthreads --enable-w32threads --disable-doc \
  --enable-libdav1d --enable-version3 --disable-programs --disable-encoders --disable-iconv --disable-xlib --disable-libxcb --disable-vaapi --enable-ffnvcodec --disable-network --disable-indevs --disable-outdevs \
  --disable-muxers --disable-bsfs --disable-filters --disable-protocols --disable-lzma --disable-bzlib --enable-zlib --extra-ldflags="-static -static-libgcc -fstack-protector"
  make -j"$(nproc)"; make install)
mkdir -p dlls
(cd lua; $X-gcc-posix -O2 -shared -static-libgcc -DLUA_BUILD_AS_DLL -o "$W/dlls/lua55.dll" $(ls *.c | grep -v '^lua\.c$\|^luac\.c$\|^onelua\.c$\|^ltests\.c$'))
$X-gcc-posix -O2 -shared -static -DSQLITE_API='__declspec(dllexport)' -DSQLITE_THREADSAFE=1 -o dlls/sqlite3.dll sqlite/sqlite3.c
$X-g++-posix -O2 -shared -static -I"$P/include" -I"$P/include/opencv4" -o dlls/opencvwrapper.dll "$U/src/lib/openCV3/ApiWrapper.cpp" -Wl,--start-group "$P"/lib/libopencv_*.a $(find b-opencv/3rdparty -name '*.a') \
  -Wl,--end-group -lole32 -loleaut32 -luuid -lstrmiids -lgdi32 -lcomdlg32 -lws2_32
for f in SDL2 SDL2_image avcodec-63 avformat-63 avutil-61 swresample-7 swscale-10 libfreetype; do cp "$P/bin/$f.dll" dlls/; done; cp "$P/bin/libprojectM-4.dll" dlls/projectM-4.dll
$X-strip -s dlls/*.dll; ls -l dlls
