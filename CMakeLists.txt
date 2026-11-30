cmake_minimum_required(VERSION 3.21)
project(HMLPlayer VERSION 0.2.0 LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)

find_package(Qt6 6.5 REQUIRED COMPONENTS Quick QuickControls2 OpenGL Network)
qt_standard_project_setup(REQUIRES 6.5)

# libmpv (MSYS2: mingw-w64-ucrt-x86_64-mpv)
find_path(MPV_INCLUDE_DIR mpv/client.h REQUIRED)
find_library(MPV_LIBRARY NAMES mpv libmpv REQUIRED)

qt_add_executable(HMLPlayer WIN32
    src/main.cpp
    src/MpvObject.h
    src/MpvObject.cpp
)

if(WIN32)
    # App icon (IDI_ICON1), the video-file icon, and version info.
    enable_language(RC)
    configure_file(resources/hmlplayer.rc.in ${CMAKE_CURRENT_BINARY_DIR}/hmlplayer.rc @ONLY)
    target_sources(HMLPlayer PRIVATE ${CMAKE_CURRENT_BINARY_DIR}/hmlplayer.rc)
endif()

qt_add_qml_module(HMLPlayer
    URI HMLPlayer
    VERSION 1.0
    QML_FILES qml/Main.qml
)

target_compile_definitions(HMLPlayer PRIVATE PROJECT_VERSION_STR="${PROJECT_VERSION}")
target_include_directories(HMLPlayer PRIVATE ${MPV_INCLUDE_DIR} ${CMAKE_CURRENT_SOURCE_DIR}/src)
target_link_libraries(HMLPlayer PRIVATE
    Qt6::Quick
    Qt6::QuickControls2
    Qt6::OpenGL
    Qt6::Network
    ${MPV_LIBRARY}
)
