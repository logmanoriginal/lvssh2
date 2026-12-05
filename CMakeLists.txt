cmake_minimum_required(VERSION 4.2)
project(lvssh2_extensions C)

# Suppress "lib" prefix on libraries
set(CMAKE_SHARED_LIBRARY_PREFIX "")

# C11 is required for <threads.h> (completion rendezvous in the extensions library)
set(CMAKE_C_STANDARD 11)
set(CMAKE_C_STANDARD_REQUIRED YES)
set(CMAKE_C_EXTENSIONS OFF)

set(
  LIBSSH2_SOURCE "GitHub"
  CACHE STRING "Source of the libssh2 library."
)
set_property(CACHE LIBSSH2_SOURCE PROPERTY STRINGS "GitHub" "Tarball")

set(
  LIBSSH2_COMMIT_HASH "a312b43325e3383c865a87bb1d26cb52e3292641"
  CACHE STRING "Commit hash of the libssh2 repository. Also accepts branch names and tags. The use of commit hashes is strongly recommended to avoid pulling malicious code. Only used when LIBSSH2_SOURCE is GitHub."
)

set(
  LIBSSH2_URL "https://libssh2.org/download/libssh2-1.11.1.tar.gz"
  CACHE STRING "URL of the libssh2 tarball. Only used when LIBSSH2_SOURCE is Tarball."
)

set(
  LIBSSH2_URL_SIG "https://libssh2.org/download/libssh2-1.11.1.tar.gz.asc"
  CACHE STRING "URL of the libssh2 tarball PGP signature. Only used when LIBSSH2_SOURCE is Tarball."
)

set(
  CRYPTO_BACKEND "OpenSSL"
  CACHE STRING "Crypto backend to use"
)
set_property(CACHE CRYPTO_BACKEND PROPERTY STRINGS "OpenSSL" "WinCNG")

set(
  OPENSSL_COMMIT_HASH "e6d19b7ea82019f3b12f1dc6c291e4d7bda36e39"
  CACHE STRING "Commit hash of the openssl repository. Also accepts branch names and tags. The use of commit hashes is strongly recommended to avoid pulling malicious code. Only used when CRYPTO_BACKEND is OpenSSL."
)

option(
  LVSSH2_ENABLE_UNSAFESEH_WIN32
  "Allow /SAFESEH:NO on Win32 builds for compatibility with toolchains that cannot link with /SAFESEH."
  OFF
)

option(
  LIBSSH2_ENABLE_DEBUG_LOGGING
  "Build libssh2 with debug trace logging (libssh2_trace)."
  OFF
)

option(
  LVSSH2_BUILD_EXTENSIONS
  "Build the LabVIEW extensions library."
  ON
)

# Set output directory to libssh2
# $<1:...> is used to prevent Visual Studio from appending a configuration name to the output directory
#          see: https://discourse.cmake.org/t/changing-output-directories/8829/2
set(CMAKE_RUNTIME_OUTPUT_DIRECTORY "$<1:${CMAKE_SOURCE_DIR}/libssh2>")
set(CMAKE_LIBRARY_OUTPUT_DIRECTORY "$<1:${CMAKE_SOURCE_DIR}/libssh2>")

set(LIBSSH2_PUBLIC_KEY 27EDEAF22F3ABCEB50DB9A125CC908FDB71E12C2)

# Determine if the build is 32-bit or 64-bit
if(CMAKE_SIZEOF_VOID_P EQUAL 8)
  set(OUTPUT_NAME_SUFFIX "_64") # Append "_64" to the output name for 64-bit builds
  set(OPENSSL_CONFIGURE_COMMAND perl Configure VC-WIN64A)
  set(OPENSSL_LIBCRYPTO_FILE libcrypto-4-x64.dll)
else()
  set(OUTPUT_NAME_SUFFIX "") # No suffix for 32-bit builds
  set(OPENSSL_CONFIGURE_COMMAND perl Configure VC-WIN32)
  set(OPENSSL_LIBCRYPTO_FILE libcrypto-4${CMAKE_SHARED_LIBRARY_SUFFIX})
endif()

# Get libssh2 source code
include(FetchContent)

find_program(PATCH_EXECUTABLE NAMES patch REQUIRED)

# Apply these patches in order to either libssh2 source.
set(LIBSSH2_PATCHES
  "${CMAKE_SOURCE_DIR}/patches/libssh2/CVE-2026-55199-17626857d20b3c9a1addfa45979dadcee1cd84a4.patch"
  "${CMAKE_SOURCE_DIR}/patches/libssh2/CVE-2026-58051-a9758da45a52bc8c630ec9493804d0c6ea30b24a.patch"
  "${CMAKE_SOURCE_DIR}/patches/libssh2/CVE-2026-66033-a2ed82d40964bbc0d64cd717aa0a5a892117d2e6.patch"
  "${CMAKE_SOURCE_DIR}/patches/libssh2/CVE-2025-15661.diff"
  "${CMAKE_SOURCE_DIR}/patches/libssh2/CVE-2026-7598.diff"
  "${CMAKE_SOURCE_DIR}/patches/libssh2/CVE-2026-7598-hardening.diff"
  "${CMAKE_SOURCE_DIR}/patches/libssh2/CVE-2026-55200.diff"
  "${CMAKE_SOURCE_DIR}/patches/libssh2/CVE-2026-58050.diff"
  "${CMAKE_SOURCE_DIR}/patches/libssh2/CVE-2026-66032.diff"
  "${CMAKE_SOURCE_DIR}/patches/libssh2/CVE-2026-66034.diff"
  "${CMAKE_SOURCE_DIR}/patches/libssh2/CVE-2026-66035.diff"
)
set(LIBSSH2_PATCH_ID "")
set(LIBSSH2_PATCH_COMMAND
  ${CMAKE_COMMAND} -E rm -f .lvssh2-patches-applied
)
foreach(LIBSSH2_PATCH IN LISTS LIBSSH2_PATCHES)
  set_property(DIRECTORY APPEND PROPERTY CMAKE_CONFIGURE_DEPENDS "${LIBSSH2_PATCH}")
  file(SHA256 "${LIBSSH2_PATCH}" LIBSSH2_PATCH_HASH)
  string(APPEND LIBSSH2_PATCH_ID "${LIBSSH2_PATCH}\n${LIBSSH2_PATCH_HASH}\n")
  list(APPEND LIBSSH2_PATCH_COMMAND
    COMMAND "${PATCH_EXECUTABLE}" -p1 --batch --forward --fuzz=0 -i "${LIBSSH2_PATCH}"
  )
endforeach()
set(LIBSSH2_PATCH_ID_FILE "${CMAKE_BINARY_DIR}/libssh2-patch-id.txt")
file(CONFIGURE OUTPUT "${LIBSSH2_PATCH_ID_FILE}" CONTENT "${LIBSSH2_PATCH_ID}")
list(APPEND LIBSSH2_PATCH_COMMAND
  COMMAND ${CMAKE_COMMAND} -E copy "${LIBSSH2_PATCH_ID_FILE}" .lvssh2-patches-applied
)

if(${LIBSSH2_SOURCE} STREQUAL "GitHub")
  FetchContent_Declare(
    libssh2
    GIT_REPOSITORY https://github.com/libssh2/libssh2.git
    GIT_TAG ${LIBSSH2_COMMIT_HASH}
    SOURCE_SUBDIR include
    PATCH_COMMAND ${LIBSSH2_PATCH_COMMAND}
  )
elseif(${LIBSSH2_SOURCE} STREQUAL "Tarball")
  # Download the tarball and its PGP signature
  file(DOWNLOAD ${LIBSSH2_URL} ${CMAKE_BINARY_DIR}/libssh2.tar.gz)
  file(DOWNLOAD ${LIBSSH2_URL_SIG} ${CMAKE_BINARY_DIR}/libssh2.tar.gz.sig)

  # Import the public key
  execute_process(
    COMMAND gpg --keyserver hkp://keyserver.ubuntu.com --recv-keys ${LIBSSH2_PUBLIC_KEY}
    RESULT_VARIABLE GPG_IMPORT_RESULT
    OUTPUT_VARIABLE GPG_IMPORT_OUTPUT
    ERROR_VARIABLE GPG_IMPORT_ERROR
  )

  if(NOT GPG_IMPORT_RESULT EQUAL 0)
    message(FATAL_ERROR "Failed to import public key: ${GPG_IMPORT_ERROR}")
  else()
    message(STATUS "Public key imported successfully.")
  endif()

  # Verify the PGP signature
  execute_process(
    COMMAND gpg --verify ${CMAKE_BINARY_DIR}/libssh2.tar.gz.sig ${CMAKE_BINARY_DIR}/libssh2.tar.gz
    RESULT_VARIABLE GPG_RESULT
    OUTPUT_VARIABLE GPG_OUTPUT
    ERROR_VARIABLE GPG_ERROR
  )

  if(NOT GPG_RESULT EQUAL 0)
    message(FATAL_ERROR "PGP signature verification failed: ${GPG_ERROR}")
  else()
    message(STATUS "PGP signature verification succeeded.")
  endif()

  # Use the verified tarball
  FetchContent_Declare(
    libssh2
    URL file://${CMAKE_BINARY_DIR}/libssh2.tar.gz
    SOURCE_SUBDIR include
    DOWNLOAD_EXTRACT_TIMESTAMP ON
    PATCH_COMMAND ${LIBSSH2_PATCH_COMMAND}
  )
else()
  message(FATAL_ERROR "Invalid value for LIBSSH2_SOURCE: ${LIBSSH2_SOURCE}")
endif()

FetchContent_MakeAvailable(libssh2)
FetchContent_GetProperties(libssh2)

if(EXISTS "${libssh2_SOURCE_DIR}/.lvssh2-patches-applied")
  file(READ "${libssh2_SOURCE_DIR}/.lvssh2-patches-applied" LIBSSH2_APPLIED_PATCH_ID)
endif()
if(NOT LIBSSH2_APPLIED_PATCH_ID STREQUAL LIBSSH2_PATCH_ID)
  message(FATAL_ERROR "libssh2 patches do not match the cached source. Use a fresh build directory.")
endif()

if(NOT CMAKE_HOST_SYSTEM_NAME STREQUAL "Windows" AND NOT CMAKE_HOST_SYSTEM_NAME STREQUAL "Linux")
  message(FATAL_ERROR "Unsupported platform")
endif()

if(LVSSH2_BUILD_EXTENSIONS)
  # Set LabVIEW base path based on the platform
  if(CMAKE_HOST_SYSTEM_NAME STREQUAL "Windows")
    message(STATUS "Windows build")
    if(CMAKE_SIZEOF_VOID_P EQUAL 8)
      set(LABVIEW_BASE_PATH "C:/Program Files/National Instruments")
    else()
      if(LVSSH2_ENABLE_UNSAFESEH_WIN32)
        message(WARNING "Building with /SAFESEH:NO. This reduces Win32 exploit mitigations and should only be used when required for compatibility.")
        add_link_options(/SAFESEH:NO)
      else()
        add_link_options(/SAFESEH)
      endif()
      set(LABVIEW_BASE_PATH "C:/Program Files (x86)/National Instruments")
    endif()
  elseif(CMAKE_HOST_SYSTEM_NAME STREQUAL "Linux")
    message(STATUS "Linux build")
    set(LABVIEW_BASE_PATH "/usr/local/natinst")
  endif()

  # Generate list of CINTOOLS directories
  set(LABVIEW_PATHS "")
  string(TIMESTAMP CURRENT_YEAR "%Y")
  if(CMAKE_HOST_SYSTEM_NAME STREQUAL "Windows")
    foreach(YEAR RANGE 2017 ${CURRENT_YEAR})
      list(APPEND LABVIEW_PATHS "${LABVIEW_BASE_PATH}/LabVIEW ${YEAR}/cintools")
    endforeach()
  elseif(CMAKE_HOST_SYSTEM_NAME STREQUAL "Linux")
    foreach(YEAR RANGE 2017 ${CURRENT_YEAR})
      if(CMAKE_SIZEOF_VOID_P EQUAL 8)
        list(APPEND LABVIEW_PATHS "${LABVIEW_BASE_PATH}/LabVIEW-${YEAR}-64/cintools")
      else()
        list(APPEND LABVIEW_PATHS "${LABVIEW_BASE_PATH}/LabVIEW-${YEAR}/cintools")
      endif()
    endforeach()
  endif()

  set(LABVIEW_NAMES "")
  if(CMAKE_HOST_SYSTEM_NAME STREQUAL "Windows")
    list(APPEND LABVIEW_NAMES "extcode.h" "labview.lib")
  elseif(CMAKE_HOST_SYSTEM_NAME STREQUAL "Linux")
    list(APPEND LABVIEW_NAMES "extcode.h" "liblv.so")
  endif()

  # Find the first existing CINTOOLS directory
  find_path(LABVIEW_CINTOOLS_DIR
    NAMES ${LABVIEW_NAMES}
    PATHS ${LABVIEW_PATHS}
    NO_DEFAULT_PATH
  )

  if(NOT LABVIEW_CINTOOLS_DIR)
    message(FATAL_ERROR "LabVIEW C Interface Tools not found")
  else()
    message(STATUS "LabVIEW C Interface Tools found at ${LABVIEW_CINTOOLS_DIR}")
  endif()

  add_subdirectory(extensions)

  if(CMAKE_HOST_SYSTEM_NAME STREQUAL "Windows")
    target_link_libraries(${PROJECT_NAME} "${LABVIEW_CINTOOLS_DIR}/labview.lib")
  elseif(CMAKE_HOST_SYSTEM_NAME STREQUAL "Linux")
    target_link_options(${PROJECT_NAME} PRIVATE "LINKER:--allow-shlib-undefined")
  endif()

  set_target_properties(${PROJECT_NAME} PROPERTIES
    OUTPUT_NAME "${PROJECT_NAME}${OUTPUT_NAME_SUFFIX}"
  )
endif()

if(LIBSSH2_ENABLE_DEBUG_LOGGING)
  set(LIBSSH2_EXTRA_CMAKE_ARGS -DENABLE_DEBUG_LOGGING=ON)
endif()

include(ExternalProject)

if(CMAKE_HOST_SYSTEM_NAME STREQUAL "Windows" AND CRYPTO_BACKEND STREQUAL "OpenSSL")
  find_package(Git REQUIRED)

  set(OPENSSL_INSTALL_DIR ${CMAKE_BINARY_DIR}/openssl)
  set(OPENSSL_INCLUDE_DIR ${OPENSSL_INSTALL_DIR}/include)

  include(ProcessorCount)
  ProcessorCount(CPU_COUNT)

  # Enable parallel build with jom if available. Use nmake as fallback.
  # Install jom into PATH from https://download.qt.io/official_releases/jom/
  find_program(JOM_EXECUTABLE jom)
  if(JOM_EXECUTABLE AND CPU_COUNT GREATER 1)
    set(OPENSSL_BUILD_COMMAND ${CMAKE_COMMAND} -E env "CL=/FS" ${JOM_EXECUTABLE} /j${CPU_COUNT})
  else()
    set(OPENSSL_BUILD_COMMAND nmake)
  endif()

  set(
    OPENSSL_CONFIGURE_OPTIONS
      no-apps
      no-docs
      no-tests
      no-module
      no-legacy
      no-makedepend
      no-quic
      no-dgram
      no-comp
      no-srp
      no-srtp
      no-psk
      no-nextprotoneg
      no-ech
      no-ssl-trace
      no-multiblock
      no-cms
      no-cmp
      no-ocsp
      no-ts
      no-ct
      no-rfc3779
      no-http
      no-aria
      no-bf # Blowfish (deprecated; optional in libssh2)
      no-cast
      no-idea
      no-rc2
      no-rc4
      no-seed
      no-sm2
      no-sm3
      no-sm4
      no-ocb
      no-siv
      no-gost
      no-ec2m
      no-md4
      no-mdc2
      no-whirlpool
      no-rmd160 # RIPEMD-16 (optional in libssh2)
      no-blake2
      no-scrypt
      no-ui-console # Never prompt for passphrases on stdin
      no-autoload-config # Do not read openssl.cnf from the compiled-in OPENSSLDIR
      no-dsa # ssh-dss is disabled in libssh2 unless LIBSSH2_DSA_ENABLE is set
      no-dh # libssh2 implements DH key exchange with BN functions
      no-camellia
      no-chacha # libssh2 ships its own chacha20-poly1305
      no-poly1305
      no-cmac
      no-siphash
      no-integrity-only-ciphers
      no-ml-dsa
      no-slh-dsa
      no-sshkdf
      no-sskdf
      no-x942kdf
      no-x963kdf
      no-kbkdf
      no-krb5kdf
      no-ikev2kdf
      no-snmpkdf
      no-srtpkdf
      no-pvkkdf
      no-winstore
      no-uplink
      no-sock
      no-async
      no-thread-pool
  )

  # OpenSSL builds in source without dependency tracking (no-makedepend), so a
  # reconfigure keeps the objects of the previous commit or options and links
  # them into the new DLL. Clean the source tree whenever either one changes.
  # file(CONFIGURE) only rewrites the file when its content changes.
  set(OPENSSL_BUILD_ID_FILE ${CMAKE_BINARY_DIR}/openssl-build-id.txt)
  file(
    CONFIGURE
    OUTPUT ${OPENSSL_BUILD_ID_FILE}
    CONTENT "${OPENSSL_COMMIT_HASH}\n${OPENSSL_CONFIGURE_COMMAND}\n${OPENSSL_CONFIGURE_OPTIONS}\n"
  )

  ExternalProject_Add(
    openssl
    GIT_REPOSITORY https://github.com/openssl/openssl.git
    GIT_TAG ${OPENSSL_COMMIT_HASH}
    GIT_SHALLOW TRUE
    GIT_SUBMODULES ""
    CONFIGURE_COMMAND
      ${OPENSSL_CONFIGURE_COMMAND}
      --prefix=${OPENSSL_INSTALL_DIR}
      --openssldir=${OPENSSL_INSTALL_DIR}
      ${OPENSSL_CONFIGURE_OPTIONS}
    BUILD_COMMAND ${OPENSSL_BUILD_COMMAND}
    BUILD_IN_SOURCE 1
    INSTALL_COMMAND ${OPENSSL_BUILD_COMMAND} install
    INSTALL_DIR ${OPENSSL_INSTALL_DIR}
  )

  ExternalProject_Add_Step(
    openssl
    clean
    COMMENT "Cleaning the OpenSSL source tree"
    COMMAND ${GIT_EXECUTABLE} clean -xdfq
    WORKING_DIRECTORY <SOURCE_DIR>
    DEPENDEES download
    DEPENDERS configure
    DEPENDS ${OPENSSL_BUILD_ID_FILE}
  )

  # Custom command to copy the OpenSSL crypto DLL to the libssh2 directory.
  # libssh2 only uses libcrypto, so libssl is not shipped.
  add_custom_command(
    TARGET openssl
    POST_BUILD
    COMMAND ${CMAKE_COMMAND} -E copy
      ${OPENSSL_INSTALL_DIR}/bin/${OPENSSL_LIBCRYPTO_FILE}
      ${CMAKE_SOURCE_DIR}/libssh2
    COMMENT "Copying ${OPENSSL_LIBCRYPTO_FILE} to the libssh2 directory"
  )

  add_library(OpenSSL::Crypto STATIC IMPORTED GLOBAL)
  set_property(TARGET OpenSSL::Crypto PROPERTY IMPORTED_LOCATION ${OPENSSL_INSTALL_DIR}/lib/libcrypto.lib)
  set_property(TARGET OpenSSL::Crypto PROPERTY INTERFACE_INCLUDE_DIRECTORIES ${OPENSSL_INCLUDE_DIR})
  add_dependencies(OpenSSL::Crypto OpenSSL)

  ExternalProject_Add(
    libssh2
    DEPENDS openssl
    SOURCE_DIR ${libssh2_SOURCE_DIR}
    CMAKE_ARGS
      -DCMAKE_RUNTIME_OUTPUT_DIRECTORY_RELEASE=$<1:${CMAKE_BINARY_DIR}>
      -DCMAKE_RUNTIME_OUTPUT_DIRECTORY_DEBUG=$<1:${CMAKE_BINARY_DIR}>
      -DCMAKE_LIBRARY_OUTPUT_DIRECTORY=$<1:${CMAKE_BINARY_DIR}>
      -DBUILD_STATIC_LIBS=OFF
      -DBUILD_EXAMPLES=OFF
      -DBUILD_TESTING=OFF
      -DLIBSSH2_NO_DEPRECATED=ON
      -DCRYPTO_BACKEND=OpenSSL
      -DOPENSSL_ROOT_DIR=${OPENSSL_INSTALL_DIR}
      -DOPENSSL_INCLUDE_DIR=${OPENSSL_INCLUDE_DIR}
      -DOPENSSL_CRYPTO_LIBRARY=${OPENSSL_INSTALL_DIR}/lib/libcrypto.lib
      -DDLL_LIBCRYPTO=${CMAKE_SOURCE_DIR}/libssh2/${OPENSSL_LIBCRYPTO_FILE} # Do not rely on libssh2 discovery
      ${LIBSSH2_EXTRA_CMAKE_ARGS}
    INSTALL_COMMAND ""
  )
else()
  ExternalProject_Add(
    libssh2
    SOURCE_DIR ${libssh2_SOURCE_DIR}
    CMAKE_ARGS
      -DCMAKE_BUILD_TYPE=${CMAKE_BUILD_TYPE}
      -DCMAKE_RUNTIME_OUTPUT_DIRECTORY_RELEASE=$<1:${CMAKE_BINARY_DIR}>
      -DCMAKE_RUNTIME_OUTPUT_DIRECTORY_DEBUG=$<1:${CMAKE_BINARY_DIR}>
      -DCMAKE_LIBRARY_OUTPUT_DIRECTORY=$<1:${CMAKE_BINARY_DIR}>
      -DBUILD_STATIC_LIBS=OFF
      -DBUILD_EXAMPLES=OFF
      -DBUILD_TESTING=OFF
      -DLIBSSH2_NO_DEPRECATED=ON
      -DCRYPTO_BACKEND=${CRYPTO_BACKEND}
      ${LIBSSH2_EXTRA_CMAKE_ARGS}
    INSTALL_COMMAND ""
  )
endif()

# Custom command to move the DLL to the libssh2 directory
add_custom_command(
  TARGET libssh2
  POST_BUILD
  COMMAND ${CMAKE_COMMAND} -E copy
    ${CMAKE_BINARY_DIR}/libssh2${CMAKE_SHARED_LIBRARY_SUFFIX}
    ${CMAKE_SOURCE_DIR}/libssh2/libssh2${OUTPUT_NAME_SUFFIX}${CMAKE_SHARED_LIBRARY_SUFFIX}
  COMMENT "Copying libssh2${OUTPUT_NAME_SUFFIX}${CMAKE_SHARED_LIBRARY_SUFFIX} to libssh2 directory"
)
