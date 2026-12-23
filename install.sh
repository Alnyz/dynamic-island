#!/usr/bin/env bash
# Installs, updates or removes Dynamic Island for the current user, in ~/.local.
# Runs from a copy of the repository, or on its own, when it downloads the island first.
set -euo pipefail

source_url=https://github.com/Alnyz/dynamic-island/archive/refs/heads/main.tar.gz
# Empty when bash got the script as text instead of a file.
file=${BASH_SOURCE[0]:-}
if [ -n "$file" ]; then
    cd "$(dirname "$(readlink -f "$file")")"
    again="git pull && ./install.sh" remove="./install.sh --uninstall"
else
    again='bash -c "$(curl -fsSL https://raw.githubusercontent.com/Alnyz/dynamic-island/main/install.sh)"'
    remove="$again -- --uninstall"
fi

prefix="$HOME/.local"
bin="$prefix/bin/dynamic-island"

say() { printf '\n\033[1m%s\033[0m\n' "$*"; }
stop() { printf '\n%s\n' "$*" >&2; exit 1; }

# TERM lets it save its settings; it is waited for, since two at once would both react to everything.
quit_island() {
    pkill -u "$(id -u)" -x dynamic-island || return 0
    for _ in {1..50}; do
        pgrep -u "$(id -u)" -x dynamic-island >/dev/null || return 0
        sleep 0.1
    done
    stop "Dynamic Island is still running. Close it and run this again."
}

uninstall() {
    [ -e "$bin" ] || stop "Dynamic Island isn't installed in $prefix."
    quit_island
    "$bin" --restore-plasma
    rm -f "$bin" "$prefix/share/applications/dynamic-island.desktop" "$prefix/share/dynamic-island/adzan.ogg"
    say "Dynamic Island is removed. Plasma shows its own volume box and notifications again."
    echo "Your settings, notes and themes are still here. Delete them if you don't want them:"
    echo "  ${XDG_CONFIG_HOME:-$HOME/.config}/dynamic-island.conf"
    echo "  ${XDG_DATA_HOME:-$HOME/.local/share}/dynamic-island"
}

# --- The extras -------------------------------------------------------------------------------
# One line each: key | ticked at first | name | what it's for | packages for pacman | dnf | zypper | apt.
# No packages means it can't be installed from here on that system, so it isn't listed.
extras=(
"sound|1|Volume and sound|scroll to change the volume, call to prayer|wireplumber pipewire|wireplumber pipewire-utils|wireplumber pipewire-tools|wireplumber pipewire-bin"
"bluetooth|1|Bluetooth|the Bluetooth button and battery|bluez-utils|bluez|bluez|bluez"
"wifi|0|Wi-Fi|the Wi-Fi button; for systems that use NetworkManager|networkmanager|NetworkManager|NetworkManager|network-manager"
"screenshot|1|Screenshots|the screenshot button|spectacle|spectacle|spectacle|kde-spectacle"
"monitor|1|System details|open System Monitor and Filelight from the island|plasma-systemmonitor filelight|plasma-systemmonitor filelight|plasma6-systemmonitor filelight|plasma-systemmonitor filelight"
"webp|1|WebP pictures|in themes and the idle animation|qt6-imageformats|qt6-qtimageformats|qt6-imageformats|qt6-image-formats-plugins"
"browser|1|Browser downloads|also needs Plasma's add-on in your browser|plasma-browser-integration|plasma-browser-integration|plasma6-browser-integration|plasma-browser-integration"
"updates|0|Update count|shows how many system updates are waiting|pacman-contrib|||"
"blur|0|Better Blur DX|the glass look's lens effect; not made by KDE|AUR|COPR||"
)

manager() {
    local m
    for m in pacman dnf zypper apt-get; do
        if command -v $m >/dev/null; then echo $m; return; fi
    done
    stop "This script knows pacman, dnf, zypper and apt. For other systems, see 'Build it yourself' in the README."
}

has() {
    case $1 in
        sound) command -v wpctl && command -v pw-play ;;
        bluetooth) command -v bluetoothctl ;;
        wifi) command -v nmcli ;;
        screenshot) command -v spectacle ;;
        monitor) command -v plasma-systemmonitor && command -v filelight ;;
        webp) compgen -G "/usr/lib*/qt6/plugins/imageformats/libqwebp.so" || compgen -G "/usr/lib/*/qt6/plugins/imageformats/libqwebp.so" ;;
        browser) command -v plasma-browser-integration-host ;;
        updates) command -v checkupdates ;;
        blur) compgen -G "/usr/lib*/qt6/plugins/kwin/effects/plugins/better_blur_dx.so" ;;
    esac >/dev/null
}

# Fills keys, names, notes, packages, ticked and present, for this system's package manager.
load_extras() {
    local column line key on name note
    case $manager in pacman) column=5 ;; dnf) column=6 ;; zypper) column=7 ;; apt-get) column=8 ;; esac
    keys=() names=() notes=() packages=() ticked=() present=()
    for line in "${extras[@]}"; do
        local wanted; wanted=$(cut -d'|' -f$column <<<"$line")
        [ -n "$wanted" ] || continue
        IFS='|' read -r key on name note _ <<<"$line"
        keys+=("$key") names+=("$name") notes+=("$note") packages+=("$wanted")
        if has "$key"; then present+=(1) ticked+=(0); else present+=(0) ticked+=("$on"); fi
    done
}

draw() {
    local i mark line width
    width=$(tput cols 2>/dev/null || echo 80)
    for i in "${!keys[@]}"; do
        mark="[ ]"
        [ "${ticked[i]}" = 0 ] || mark="[x]"
        [ "${present[i]}" = 0 ] || mark=" ✓ "
        printf -v line '%s %-18s %s' "$mark" "${names[i]}" "${notes[i]}"
        [ "${present[i]}" = 0 ] || printf -v line '%s %-18s %s' "$mark" "${names[i]}" "already installed"
        line=${line:0:width-3}
        if [ "$i" = "$at" ]; then printf '\r\033[2K\033[7m> %s\033[0m\n' "$line"; else printf '\r\033[2K  %s\n' "$line"; fi
    done
}

choose_extras() {
    local at=0 key rest
    say "Dynamic Island for KDE Plasma"
    echo "Some parts of it need other programs. Tick the ones you want."
    printf '↑ ↓ move   Space tick   Enter install   q quit\n\n'
    printf '\033[?25l'
    draw
    while true; do
        IFS= read -rsn1 key || stop "Stopped. Nothing was installed."
        if [ "$key" = $'\033' ]; then
            rest=""
            read -rsn2 -t 0.1 rest || true
            case $rest in '[A'|OA) key=k ;; '[B'|OB) key=j ;; *) continue ;; esac
        fi
        case $key in
            k) at=$(( (at + ${#keys[@]} - 1) % ${#keys[@]} )) ;;
            j) at=$(( (at + 1) % ${#keys[@]} )) ;;
            ' ') [ "${present[at]}" = 1 ] || ticked[at]=$(( 1 - ticked[at] )) ;;
            '') break ;;
            q) stop "Stopped. Nothing was installed." ;;
        esac
        printf '\033[%dA' "${#keys[@]}"
        draw
    done
    printf '\033[?25h'
}

# --- Packages ---------------------------------------------------------------------------------
# Fedora and openSUSE can look packages up by what they contain, so both share these names.
devel=("cmake(Qt6Quick)" "cmake(Qt6Widgets)" "cmake(Qt6DBus)" "cmake(Qt6Network)" "cmake(Qt6Concurrent)" "cmake(Qt6ShaderTools)"
       "cmake(KF6CalendarCore)" "cmake(KF6GuiAddons)" "cmake(KF6Config)" "cmake(KF6IdleTime)" "cmake(KF6GlobalAccel)"
       "cmake(KF6WindowSystem)" "cmake(LayerShellQt)" "pkgconfig(dbus-1)")

root() { if [ "$(id -u)" = 0 ]; then "$@"; else sudo "$@"; fi; }

install_packages() {
    local want=() i
    for i in "${!keys[@]}"; do
        if [ "${ticked[i]}" = 1 ] && [ "${keys[i]}" != blur ]; then
            # Split on purpose: one extra can be two packages.
            # shellcheck disable=SC2206
            want+=(${packages[i]})
        fi
    done
    case $manager in
        pacman)
            root pacman -S --needed ${yes:+--noconfirm} base-devel cmake ninja qt6-base qt6-declarative qt6-shadertools \
                layer-shell-qt kirigami kcalendarcore kguiaddons kconfig kidletime kglobalaccel kwindowsystem \
                plasma-workspace plasma-pa "${want[@]}" ||
                stop "The packages didn't install. If some weren't found, update your system with 'sudo pacman -Syu' and run this again." ;;
        dnf)
            root dnf install ${yes:+-y} gcc-c++ cmake ninja-build "${devel[@]}" kf6-kirigami plasma-workspace plasma-pa "${want[@]}" ;;
        zypper)
            root zypper ${yes:+--non-interactive} install gcc-c++ cmake ninja "${devel[@]}" kf6-kirigami-imports \
                plasma6-workspace plasma6-pa "${want[@]}" ;;
        apt-get)
            root apt-get install ${yes:+-y} g++ cmake ninja-build pkg-config qt6-base-dev qt6-declarative-dev qt6-shadertools-dev \
                liblayershellqtinterface-dev libkf6calendarcore-dev libkf6guiaddons-dev libkf6config-dev libkf6idletime-dev \
                libkf6globalaccel-dev libkf6windowsystem-dev libdbus-1-dev qml6-module-org-kde-kirigami \
                plasma-workspace plasma-pa "${want[@]}" ;;
    esac
}

wants() {
    local i
    for i in "${!keys[@]}"; do [ "${keys[i]}" != "$1" ] || [ "${ticked[i]}" != 1 ] || return 0; done
    return 1
}

# Last, and never fatal: the island works without it.
install_blur() {
    local name=kwin-effects-better-blur-dx helper
    if [ "$manager" = dnf ]; then
        root dnf copr enable infinality/$name && root dnf install $name
        return
    fi
    for helper in paru yay; do
        if command -v $helper >/dev/null; then $helper -S --needed $name; return; fi
    done
    local dir; dir=$(mktemp -d)
    root pacman -S --needed git && git clone "https://aur.archlinux.org/$name.git" "$dir/$name" && (cd "$dir/$name" && makepkg -si)
    local result=$?
    rm -rf "$dir"
    return $result
}

# --- Start ------------------------------------------------------------------------------------
yes="" download=""
trap 'printf "\033[?25h"; [ -z "$download" ] || rm -rf "$download"' EXIT
case "${1:-}" in
    "") [ -t 0 ] || stop "Run this in a terminal, or add --yes to install the usual extras without asking." ;;
    --yes) yes=1 ;;
    --uninstall) uninstall; exit ;;
    *) echo "Usage: install.sh [--yes | --uninstall]"; exit 2 ;;
esac

# Checked before anything is installed. Over SSH or on a console these are empty, and that's fine.
[ -z "${KDE_SESSION_VERSION:-}" ] || [ "$KDE_SESSION_VERSION" = 6 ] || stop "Dynamic Island needs KDE Plasma 6. For Plasma 5, see the README."
case "${XDG_CURRENT_DESKTOP:-KDE}" in *KDE*) ;; *) stop "Dynamic Island only works on KDE Plasma. This is $XDG_CURRENT_DESKTOP." ;; esac
[ "${XDG_SESSION_TYPE:-}" != x11 ] || stop "Dynamic Island needs Wayland. Log out and choose 'Plasma (Wayland)' on the login screen."

manager=$(manager)
load_extras
[ -n "$yes" ] || choose_extras

say "Installing what it needs"
install_packages

if [ -z "$file" ]; then
    say "Downloading Dynamic Island"
    download=$(mktemp -d)
    curl -fL "$source_url" | tar -xz -C "$download" --strip-components=1
    cd "$download"
fi

say "Building"
cmake -S . -B build/install -G Ninja -DCMAKE_BUILD_TYPE=Release -DBUILD_TESTING=OFF -DCMAKE_INSTALL_PREFIX="$prefix"
cmake --build build/install

say "Installing"
quit_island
cmake --install build/install

if wants blur; then
    say "Installing Better Blur DX"
    if install_blur; then
        echo "To use it, open System Settings → Desktop Effects, turn off Blur and turn on Better Blur DX."
        echo "If it stops working after a Plasma update, install it again."
    else
        echo "Better Blur DX didn't install. Everything else did."
    fi
fi

if [ -n "${WAYLAND_DISPLAY:-}" ]; then
    setsid -f "$bin" >/dev/null 2>&1 </dev/null
    say "Done. Dynamic Island is at the top of your screen."
else
    say "Done. Open Dynamic Island from the app menu."
fi
echo "To start it at login: Settings → General → Start at login."
echo "To update it: $again"
echo "To remove it: $remove"
