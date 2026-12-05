# This script builds the project for different OS types.
# It supports Windows (msys) and Linux (linux-gnu).
# Options:
#   - build.sh [Release|Debug] [OpenSSL|WinCNG]

set -e

build_type=${1:-Release}
crypto_backend=${2:-OpenSSL}

if [[ "$OSTYPE" == "msys"* || "$OSTYPE" == "cygwin"* ]]; then
    generator="Visual Studio 18 2026"
    build_archs=("Win32" "x64")
elif [[ "$OSTYPE" == "linux-gnu"* ]]; then
    generator="Unix Makefiles"
    build_archs=("x64")
else
    echo "Unsupported OS: $OSTYPE"
    exit 1
fi

for arch in "${build_archs[@]}"; do
    echo "Building $arch..."
    cmake_cmd="cmake -B build/$arch -S . -G \"$generator\""

    if [[ "$generator" == "Visual Studio 18 2026" ]]; then
        cmake_cmd+=" -A \"$arch\""

        if [[ "$arch" == "Win32" ]]; then
            # SAFESH:NO is required to prevent linker errors when building with Visual Studio
            cmake_cmd+=" -DLVSSH2_ENABLE_UNSAFESEH_WIN32=ON"
        fi
    fi

    if [[ "$build_type" == "Release" ]]; then
        cmake_cmd+=" -DLIBSSH2_SOURCE=Tarball"
        cmake_cmd+=" -DLIBSSH2_URL=https://libssh2.org/download/libssh2-1.11.1.tar.gz"
        cmake_cmd+=" -DLIBSSH2_URL_SIG=https://libssh2.org/download/libssh2-1.11.1.tar.gz.asc"
    else
        cmake_cmd+=" -DCMAKE_BUILD_TYPE=Debug"
        cmake_cmd+=" -DLIBSSH2_SOURCE=GitHub"
        cmake_cmd+=" -DLIBSSH2_COMMIT_HASH=a312b43325e3383c865a87bb1d26cb52e3292641"
        cmake_cmd+=" -DLIBSSH2_ENABLE_DEBUG_LOGGING=ON"
    fi

    cmake_cmd+=" -DCRYPTO_BACKEND=$crypto_backend"

    if [[ "$crypto_backend" == "OpenSSL" ]]; then
        cmake_cmd+=" -DOPENSSL_COMMIT_HASH=e6d19b7ea82019f3b12f1dc6c291e4d7bda36e39"
    fi

    eval $cmake_cmd
    cmake --build "build/$arch" --config $build_type
done
