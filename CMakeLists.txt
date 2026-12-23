cmake_minimum_required(VERSION 3.24)
project(dynamic-island LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)

find_package(Qt6 6.8 REQUIRED COMPONENTS Gui Quick DBus Network Widgets ShaderTools Concurrent)
find_package(KF6CalendarCore REQUIRED)
find_package(KF6GuiAddons REQUIRED)
find_package(KF6Config REQUIRED)
find_package(KF6IdleTime REQUIRED)
find_package(KF6GlobalAccel REQUIRED)
find_package(KF6WindowSystem REQUIRED)
find_package(PkgConfig REQUIRED)
pkg_check_modules(DBUS1 REQUIRED IMPORTED_TARGET dbus-1)
find_package(LayerShellQt REQUIRED)
qt_standard_project_setup(REQUIRES 6.8)

qt_add_executable(dynamic-island src/main.cpp)
file(GLOB ICONS RELATIVE ${CMAKE_SOURCE_DIR} CONFIGURE_DEPENDS data/icons/*.svg)
qt_add_qml_module(dynamic-island
    URI Island
    SOURCES src/inputregion.h src/inputregion.cpp src/notifier.h src/notifier.cpp src/systemstatus.h src/systemstatus.cpp src/systemstats.h src/systemstats.cpp src/appconfig.h src/appconfig.cpp src/calendarsource.h src/calendarsource.cpp src/clipboardhistory.h src/clipboardhistory.cpp src/notesstore.h src/notesstore.cpp src/todostore.h src/todostore.cpp src/covercolor.h src/covercolor.cpp src/blursettings.h src/blursettings.cpp src/windowactivator.h src/windowactivator.cpp src/notificationwatcher.h src/notificationwatcher.cpp src/notificationlog.h src/notificationlog.cpp src/bluetoothwatcher.h src/bluetoothwatcher.cpp src/plasmasettings.h src/plasmasettings.cpp src/camerawatcher.h src/camerawatcher.cpp src/capslockwatcher.h src/capslockwatcher.cpp src/updateswatcher.h src/updateswatcher.cpp src/jobwatcher.h src/jobwatcher.cpp src/fullscreenwatcher.h src/fullscreenwatcher.cpp src/panelshortcut.h src/panelshortcut.cpp src/mpriseeks.h src/mpriseeks.cpp src/islandfont.h src/islandfont.cpp src/soundplayer.h src/soundplayer.cpp src/themestore.h src/themestore.cpp
    QML_FILES qml/Main.qml qml/logic.js qml/PlayerSource.qml qml/MprisPlayers.qml qml/Bars.qml qml/Island.qml qml/ControlButton.qml qml/GlyphIcon.qml qml/CoverArt.qml qml/CoverShadow.qml qml/MusicPlayer.qml qml/HomePanel.qml qml/TimerModel.qml qml/TimerCard.qml qml/QuickButtons.qml qml/weather.js qml/WeatherSource.qml qml/WeatherCard.qml qml/MonthCalendar.qml qml/UpNext.qml qml/MusicCard.qml qml/Prefs.qml qml/Tape.qml qml/TimerTab.qml qml/Pill.qml qml/PixelCat.qml qml/IdleArt.qml qml/VolumeSlider.qml qml/Mixer.qml qml/SoundSource.qml qml/SettingsWindow.qml qml/ClipboardTab.qml qml/NotesTab.qml qml/AlertView.qml qml/ShelfTab.qml qml/QuickLinksTab.qml qml/ColorTab.qml qml/JobsModel.qml qml/NotificationHistory.qml qml/NotificationsTab.qml qml/TodoList.qml qml/LyricsSource.qml qml/LyricsView.qml qml/UpdatesTab.qml qml/Slide.qml qml/TourCard.qml qml/PillMenu.qml qml/PeekSeekBar.qml qml/LivePosition.qml qml/CoverFlyer.qml qml/BluetoothDevices.qml qml/PrayerCard.qml qml/PrayerSource.qml qml/SystemTab.qml qml/ThemePicker.qml
    RESOURCES ${ICONS}
)
target_include_directories(dynamic-island PRIVATE src)
qt_add_resources(dynamic-island "kwin" PREFIX "/" FILES data/kwin/fullscreen.js data/prayer.svg)
qt_add_resources(dynamic-island "fonts" PREFIX "/" FILES data/fonts/Inter-Light.ttf data/fonts/Inter-Regular.ttf data/fonts/Inter-Medium.ttf data/fonts/Inter-SemiBold.ttf data/fonts/Inter-Bold.ttf)
# Themes ship inside the app, so they can't mix with the user's own in a ~/.local install.
file(GLOB_RECURSE THEMES RELATIVE ${CMAKE_SOURCE_DIR} CONFIGURE_DEPENDS themes/*.json themes/*.png themes/*.jpg themes/*.jpeg themes/*.webp)
qt_add_resources(dynamic-island "themes" PREFIX "/" FILES ${THEMES})
qt_add_shaders(dynamic-island "shaders" PREFIX "/" FILES shaders/aurora.frag shaders/wave.frag shaders/fireflies.frag shaders/picture.frag)
target_link_libraries(dynamic-island PRIVATE Qt6::Widgets Qt6::Quick Qt6::DBus Qt6::Network Qt6::Concurrent KF6::CalendarCore KF6::GuiAddons KF6::ConfigCore KF6::IdleTime KF6::GlobalAccel KF6::WindowSystem PkgConfig::DBUS1 LayerShellQt::Interface)

include(GNUInstallDirs)
install(TARGETS dynamic-island)
# Call to prayer: "Beautiful adhan" by Adam-synagda, Wikimedia Commons, CC0, EQ and loudness adjusted.
install(FILES data/adzan.ogg DESTINATION ${CMAKE_INSTALL_DATADIR}/dynamic-island)

configure_file(data/dynamic-island.desktop.in dynamic-island.desktop @ONLY)
install(FILES ${CMAKE_BINARY_DIR}/dynamic-island.desktop DESTINATION ${CMAKE_INSTALL_DATADIR}/applications)

option(BUILD_TESTING "Build the tests" ON)
if(NOT BUILD_TESTING)
    return()
endif()

enable_testing()
find_program(QMLTESTRUNNER qmltestrunner HINTS ${QT6_INSTALL_PREFIX}/${QT6_INSTALL_BINS} /usr/lib/qt6/bin REQUIRED)
add_test(NAME qml COMMAND ${QMLTESTRUNNER} -input ${CMAKE_SOURCE_DIR}/tests -import ${CMAKE_BINARY_DIR})
# Hidden window: the tests simulate the mouse, and a visible one pops up on screen and catches the real pointer.
# The themes test reads themes/*/theme.json.
set_tests_properties(qml PROPERTIES ENVIRONMENT "QT_QPA_PLATFORM=offscreen;QML_XHR_ALLOW_FILE_READ=1")

find_package(Qt6 REQUIRED COMPONENTS Test QuickTest)
# A private session bus, so the fake players never meet the real ones.
qt_add_executable(tst_mpriseeks tests/cpp/tst_mpriseeks.cpp src/mpriseeks.cpp src/mpriseeks.h)
target_include_directories(tst_mpriseeks PRIVATE src)
target_link_libraries(tst_mpriseeks PRIVATE Qt6::Test Qt6::DBus Qt6::Qml)
add_test(NAME cpp_mpriseeks COMMAND dbus-run-session -- $<TARGET_FILE:tst_mpriseeks>)
qt_add_executable(tst_systemstatus tests/cpp/tst_systemstatus.cpp src/systemstatus.cpp src/systemstatus.h)
target_include_directories(tst_systemstatus PRIVATE src)
target_link_libraries(tst_systemstatus PRIVATE Qt6::Test Qt6::Gui Qt6::DBus Qt6::Qml KF6::IdleTime)
add_test(NAME cpp_systemstatus COMMAND tst_systemstatus)
qt_add_executable(tst_systemstats tests/cpp/tst_systemstats.cpp src/systemstats.cpp src/systemstats.h src/systemstatus.cpp src/systemstatus.h)
target_include_directories(tst_systemstats PRIVATE src)
target_link_libraries(tst_systemstats PRIVATE Qt6::Test Qt6::Gui Qt6::DBus Qt6::Qml KF6::IdleTime KF6::ConfigCore)
add_test(NAME cpp_systemstats COMMAND tst_systemstats)

qt_add_executable(tst_calendar tests/cpp/tst_calendar.cpp src/calendarsource.cpp src/calendarsource.h)
target_include_directories(tst_calendar PRIVATE src)
target_link_libraries(tst_calendar PRIVATE Qt6::Test Qt6::Network Qt6::Qml Qt6::Concurrent KF6::CalendarCore)
add_test(NAME cpp_calendar COMMAND tst_calendar)

qt_add_executable(tst_appconfig tests/cpp/tst_appconfig.cpp src/appconfig.cpp src/appconfig.h)
target_include_directories(tst_appconfig PRIVATE src)
target_link_libraries(tst_appconfig PRIVATE Qt6::Test Qt6::Qml)
add_test(NAME cpp_appconfig COMMAND tst_appconfig)

qt_add_executable(tst_clipboard tests/cpp/tst_clipboard.cpp src/clipboardhistory.cpp src/clipboardhistory.h)
target_include_directories(tst_clipboard PRIVATE src)
target_link_libraries(tst_clipboard PRIVATE Qt6::Test Qt6::Gui Qt6::Qml KF6::GuiAddons)
add_test(NAME cpp_clipboard COMMAND tst_clipboard)

qt_add_executable(tst_notes tests/cpp/tst_notes.cpp src/notesstore.cpp src/notesstore.h)
target_include_directories(tst_notes PRIVATE src)
target_link_libraries(tst_notes PRIVATE Qt6::Test Qt6::Qml)
add_test(NAME cpp_notes COMMAND tst_notes)

qt_add_executable(tst_themestore tests/cpp/tst_themestore.cpp src/themestore.cpp src/themestore.h)
target_include_directories(tst_themestore PRIVATE src)
target_compile_definitions(tst_themestore PRIVATE THEMES_DIR="${CMAKE_SOURCE_DIR}/themes")
target_link_libraries(tst_themestore PRIVATE Qt6::Test Qt6::Gui Qt6::Qml)
add_test(NAME cpp_themestore COMMAND tst_themestore)

qt_add_executable(tst_todo tests/cpp/tst_todo.cpp src/todostore.cpp src/todostore.h)
target_include_directories(tst_todo PRIVATE src)
target_link_libraries(tst_todo PRIVATE Qt6::Test Qt6::Qml)
add_test(NAME cpp_todo COMMAND tst_todo)

qt_add_executable(tst_covercolor tests/cpp/tst_covercolor.cpp src/covercolor.cpp src/covercolor.h)
target_include_directories(tst_covercolor PRIVATE src)
target_link_libraries(tst_covercolor PRIVATE Qt6::Test Qt6::Gui Qt6::Network Qt6::Qml)
add_test(NAME cpp_covercolor COMMAND tst_covercolor)

qt_add_executable(tst_islandfont tests/cpp/tst_islandfont.cpp src/islandfont.cpp src/islandfont.h)
target_include_directories(tst_islandfont PRIVATE src)
target_link_libraries(tst_islandfont PRIVATE Qt6::Test Qt6::Widgets Qt6::Quick)
add_test(NAME cpp_islandfont COMMAND tst_islandfont)
set_tests_properties(cpp_islandfont PROPERTIES ENVIRONMENT QT_QPA_PLATFORM=offscreen)

qt_add_executable(tst_blursettings tests/cpp/tst_blursettings.cpp src/blursettings.cpp src/blursettings.h src/appconfig.cpp src/appconfig.h)
target_include_directories(tst_blursettings PRIVATE src)
target_link_libraries(tst_blursettings PRIVATE Qt6::Test Qt6::DBus Qt6::Qml KF6::ConfigCore)
add_test(NAME cpp_blursettings COMMAND tst_blursettings)

qt_add_executable(tst_windowactivator tests/cpp/tst_windowactivator.cpp src/windowactivator.cpp src/windowactivator.h)
target_include_directories(tst_windowactivator PRIVATE src)
target_link_libraries(tst_windowactivator PRIVATE Qt6::Test Qt6::DBus Qt6::Qml)
add_test(NAME cpp_windowactivator COMMAND tst_windowactivator)

qt_add_executable(tst_history tests/cpp/tst_history.cpp src/notificationlog.cpp src/notificationlog.h)
target_include_directories(tst_history PRIVATE src)
target_link_libraries(tst_history PRIVATE Qt6::Test Qt6::Qml)
add_test(NAME cpp_history COMMAND tst_history)

qt_add_executable(tst_watchers tests/cpp/tst_watchers.cpp src/notificationwatcher.cpp src/notificationwatcher.h src/jobwatcher.cpp src/jobwatcher.h src/bluetoothwatcher.cpp src/bluetoothwatcher.h
    src/plasmasettings.cpp src/plasmasettings.h src/camerawatcher.cpp src/camerawatcher.h src/capslockwatcher.cpp src/capslockwatcher.h src/updateswatcher.cpp src/updateswatcher.h src/fullscreenwatcher.cpp src/fullscreenwatcher.h src/inputregion.cpp src/inputregion.h)
target_include_directories(tst_watchers PRIVATE src)
target_link_libraries(tst_watchers PRIVATE Qt6::Test Qt6::Gui Qt6::DBus Qt6::Qml KF6::ConfigCore KF6::WindowSystem PkgConfig::DBUS1 LayerShellQt::Interface)
add_test(NAME cpp_watchers COMMAND tst_watchers)
set_tests_properties(cpp_watchers PROPERTIES ENVIRONMENT QT_QPA_PLATFORM=offscreen)
