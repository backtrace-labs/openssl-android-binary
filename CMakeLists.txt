if (NOT ANDROID)
    message(FATAL_ERROR "Only Android is supported by this repository.")
endif()

message(STATUS "Using OpenSSL Android binary repository for ${ANDROID_ABI}.")

add_library(openssl-android-binary INTERFACE)

if (${ANDROID_ABI} STREQUAL "x86_64")
    target_include_directories(openssl-android-binary INTERFACE "${CMAKE_CURRENT_SOURCE_DIR}/openssl-x86_64/include")
    target_link_directories(openssl-android-binary INTERFACE "${CMAKE_CURRENT_SOURCE_DIR}/openssl-x86_64/lib")
    add_library(backtrace_libssl STATIC IMPORTED)
    set_target_properties(backtrace_libssl PROPERTIES IMPORTED_LOCATION "${CMAKE_CURRENT_SOURCE_DIR}/openssl-x86_64/lib/libssl.a")
    add_library(backtrace_libcrypto STATIC IMPORTED)
    set_target_properties(backtrace_libcrypto PROPERTIES IMPORTED_LOCATION "${CMAKE_CURRENT_SOURCE_DIR}/openssl-x86_64/lib/libcrypto.a")
    target_link_libraries(openssl-android-binary INTERFACE "backtrace_libssl" "backtrace_libcrypto")
elseif(${ANDROID_ABI} STREQUAL "arm64-v8a")
    target_include_directories(openssl-android-binary INTERFACE "${CMAKE_CURRENT_SOURCE_DIR}/openssl-arm64-v8a/include")
    target_link_directories(openssl-android-binary INTERFACE "${CMAKE_CURRENT_SOURCE_DIR}/openssl-arm64-v8a/lib")
    add_library(backtrace_libssl STATIC IMPORTED)
    set_target_properties(backtrace_libssl PROPERTIES IMPORTED_LOCATION "${CMAKE_CURRENT_SOURCE_DIR}/openssl-arm64-v8a/lib/libssl.a")
    add_library(backtrace_libcrypto STATIC IMPORTED)
    set_target_properties(backtrace_libcrypto PROPERTIES IMPORTED_LOCATION "${CMAKE_CURRENT_SOURCE_DIR}/openssl-arm64-v8a/lib/libcrypto.a")
    target_link_libraries(openssl-android-binary INTERFACE "backtrace_libssl" "backtrace_libcrypto")
elseif(${ANDROID_ABI} STREQUAL "armeabi-v7a")
    target_include_directories(openssl-android-binary INTERFACE "${CMAKE_CURRENT_SOURCE_DIR}/openssl-armeabi-v7a/include")
    target_link_directories(openssl-android-binary INTERFACE "${CMAKE_CURRENT_SOURCE_DIR}/openssl-armeabi-v7a/lib")
    add_library(backtrace_libssl STATIC IMPORTED)
    set_target_properties(backtrace_libssl PROPERTIES IMPORTED_LOCATION "${CMAKE_CURRENT_SOURCE_DIR}/openssl-armeabi-v7a/lib/libssl.a")
    add_library(backtrace_libcrypto STATIC IMPORTED)
    set_target_properties(backtrace_libcrypto PROPERTIES IMPORTED_LOCATION "${CMAKE_CURRENT_SOURCE_DIR}/openssl-armeabi-v7a/lib/libcrypto.a")
    target_link_libraries(openssl-android-binary INTERFACE "backtrace_libssl" "backtrace_libcrypto")
else()
    message(WARNING "${ANDROID_ABI} is not supported by the openssl-android-binary repository.")
endif()

# Keep the OpenSSL symbols out of the dynamic symbol table of the library that links these archives.
# They are an implementation detail of the HTTPS upload:
# exporting them invites clashes with another OpenSSL or BoringSSL in the same process, and stops the linker from dropping the code that is never called.
target_link_libraries(openssl-android-binary INTERFACE
    "-Wl,--exclude-libs,libssl.a" "-Wl,--exclude-libs,libcrypto.a")
