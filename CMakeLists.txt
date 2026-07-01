cmake_minimum_required(VERSION 3.14)
project(d_bvh CXX)

set(CMAKE_CXX_STANDARD 11)
set(CMAKE_CXX_STANDARD_REQUIRED ON)

# Position-independent code so the static lib can link into D executables
# built by dmd / ldc without relocation errors.
set(CMAKE_POSITION_INDEPENDENT_CODE ON)

# No shared libs — dub consumers always want the static archive.
set(BUILD_SHARED_LIBS OFF CACHE BOOL "" FORCE)

# ---- C shim (the only build artefact we produce) --------------------------
add_library(dbvh_c STATIC csrc/dbvh_c.cpp)

target_include_directories(dbvh_c
    PUBLIC  ${CMAKE_CURRENT_SOURCE_DIR}/include
    PRIVATE ${CMAKE_CURRENT_SOURCE_DIR}/extern/nanort
)

# GCC/Clang warning flags only — MSVC (cl) doesn't understand -W* and would choke.
if(NOT MSVC)
    target_compile_options(dbvh_c PRIVATE
        -Wall
        -Wno-deprecated-declarations
        # nanort uses unsigned/signed comparisons internally; silence for clean build
        -Wno-sign-compare
        -Wno-unused-parameter
    )
endif()
