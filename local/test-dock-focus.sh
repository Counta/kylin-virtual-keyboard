#!/bin/bash
# Run the built keyboard against a mock XWayland client on a private desktop.
set -euo pipefail
cd "$(dirname "$(realpath "$0")")/.."
export HOME=$(mktemp -d /tmp/kylin-focus.XXXXXXXX)
export TEST_WIDTH=2400 TEST_HEIGHT=1600
if [[ ${1:-} == portrait ]]; then
    export TEST_WIDTH=1600 TEST_HEIGHT=2400
fi
export XDG_CONFIG_HOME="$HOME/config" XDG_RUNTIME_DIR="$HOME/run"
export XDG_CACHE_HOME="$HOME/cache" XDG_DATA_HOME="$HOME/data"
export GSETTINGS_BACKEND=keyfile QT_IM_MODULE=compose
unset DISPLAY WAYLAND_DISPLAY XAUTHORITY SESSION_MANAGER
mkdir -m700 "$XDG_RUNTIME_DIR"
mkdir -p "$XDG_CONFIG_HOME/kylinsoft"
printf '[placementMode]\nplacementMode=false\n' > "$XDG_CONFIG_HOME/kylinsoft/kylin virtual keyboard.conf"
gsettings set org.ukui.virtualkeyboard virtual-keyboard-scale-factor 80
gsettings set org.ukui.virtualkeyboard animation-enabled false
gsettings set org.ukui.virtualkeyboard preload-view-enabled true

# Do not auto-start real input services in the test bus.
cat > "$HOME/bus.conf" <<BUS
<busconfig>
  <type>session</type>
  <listen>unix:tmpdir=/tmp</listen>
  <auth>EXTERNAL</auth>
  <policy context="default">
    <allow user="$UID"/><allow send_destination="*"/>
    <allow receive_sender="*"/><allow own="*"/>
  </policy>
</busconfig>
BUS
cat > "$HOME/session" <<'SESSION'
#!/bin/bash
set -euo pipefail
cd "$TEST_ROOT"
# Keep QtSingleApplication's lock and socket away from the running keyboard.
export TMPDIR="$HOME" XDG_CURRENT_DESKTOP=KDE GSETTINGS_BACKEND=keyfile
# A headless KWin can start without a published work area.
xprop -root -f _NET_WORKAREA 32c -set _NET_WORKAREA "0, 0, $TEST_WIDTH, $TEST_HEIGHT"
xmessage -buttons OK 'Focus target' &
QT_QPA_PLATFORM=xcb QT_QUICK_BACKEND=software build/kylin-virtual-keyboard &
keyboard=$!
build/kylin-workarea "$keyboard" &
helper=$!
trap 'kill "$keyboard" "$helper" 2>/dev/null || true' EXIT
callvk() {
    busctl --user call org.fcitx.Fcitx5.VirtualKeyboard /org/fcitx/virtualkeyboard/impanel \
        org.fcitx.Fcitx5.VirtualKeyboard1 "$@"
}
area() { xprop -root _NET_WORKAREA | awk '{print $NF}'; }
for i in {1..100}; do
    if callvk IsVirtualKeyboardVisible 2>/dev/null; then break; fi
    sleep .1
done
target=$(xprop -root _NET_ACTIVE_WINDOW)
[[ "$target" == *'window id # 0x'* && "$target" != *' 0x0' ]]
stdbuf -oL xprop -root -spy _NET_ACTIVE_WINDOW > "$HOME/focus" &
monitor=$!
for i in 1 2; do
    callvk ShowVirtualKeyboard
    sleep 1.2
    [[ $(callvk IsVirtualKeyboardVisible) == 'b true' ]]
    height=$(area)
    [[ "$height" =~ ^[0-9]+$ ]] && (( height > 0 && height < TEST_HEIGHT )) || exit 1
    callvk HideVirtualKeyboard
    sleep .8
    [[ $(area) == "$TEST_HEIGHT" ]]
done
# Simulate a client that loses input focus on shrink and regains it on
# restore. Wait for the actual work area changes, not the D-Bus replies.
waitArea() {
    for i in {1..60}; do
        if [[ $(area) == "$1" ]]; then return 0; fi
        sleep .04
    done
    return 1
}
for i in 1 2; do
    callvk ShowVirtualKeyboard
    waitArea "$height"
    callvk HideVirtualKeyboard
    waitArea "$TEST_HEIGHT"
done
callvk ShowVirtualKeyboard
sleep 1
[[ $(callvk IsVirtualKeyboardVisible) == 'b true' ]]
[[ $(area) == "$TEST_HEIGHT" ]]
callvk HideVirtualKeyboard
sleep .6
[[ $(callvk IsVirtualKeyboardVisible) == 'b false' ]]
callvk ShowVirtualKeyboard
waitArea "$height"
callvk HideVirtualKeyboard
waitArea "$TEST_HEIGHT"
kill "$monitor"
[[ -s "$HOME/focus" ]]
if grep -Fvx "$target" "$HOME/focus"; then exit 1; fi
touch "$HOME/passed"
SESSION
chmod +x "$HOME/session"
export TEST_ROOT="$PWD"
echo "Test directory: $HOME"
timeout 45 dbus-run-session --config-file="$HOME/bus.conf" -- kwin_wayland \
    --virtual --width "$TEST_WIDTH" --height "$TEST_HEIGHT" --xwayland --no-kactivities \
    --no-global-shortcuts --no-lockscreen --exit-with-session "$HOME/session" \
    >"$HOME/session.log" 2>&1
test -f "$HOME/passed"
echo "PASS: Dock preserved focus, broke the resize loop and resumed reservation"
