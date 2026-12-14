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
export GSETTINGS_BACKEND=keyfile QT_IM_MODULE=compose QT_FORCE_STDERR_LOGGING=1
unset DISPLAY WAYLAND_DISPLAY XAUTHORITY SESSION_MANAGER
mkdir -m700 "$XDG_RUNTIME_DIR"
mkdir -p "$XDG_CONFIG_HOME/kylinsoft"
printf '[placementMode]\nplacementMode=false\n' > "$XDG_CONFIG_HOME/kylinsoft/kylin virtual keyboard.conf"
gsettings set org.ukui.virtualkeyboard virtual-keyboard-scale-factor 80
gsettings set org.ukui.virtualkeyboard animation-enabled false
gsettings set org.ukui.virtualkeyboard preload-view-enabled true

# A native test client with the same app id as WeChat. No real account or IM.
c++ -fPIC -x c++ - -o "$HOME/wechat" $(pkg-config --cflags --libs Qt6Widgets) <<'CPP'
#include <QApplication>
#include <QPlainTextEdit>
int main(int argc, char **argv) {
    QApplication app(argc, argv);
    QPlainTextEdit editor;
    editor.showMaximized();
    return app.exec();
}
CPP
cat > "$HOME/observe.js" <<'JS'
workspace.windowAdded.connect(function(w) {
    if (w.resourceClass !== "wechat") return;
    function record() { print("EditorFrame", w.y, w.height, w.active); }
    record();
    w.frameGeometryChanged.connect(record);
    w.activeChanged.connect(record);
});
JS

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
kill "$monitor"
[[ -s "$HOME/focus" ]]
if grep -Fvx "$target" "$HOME/focus"; then exit 1; fi
id=$(busctl --user call org.kde.KWin /Scripting org.kde.kwin.Scripting loadScript ss \
    "$HOME/observe.js" observe | cut -d' ' -f2)
busctl --user call org.kde.KWin "/Scripting/Script$id" org.kde.kwin.Script run
QT_QPA_PLATFORM=wayland "$HOME/wechat" &
sleep 1
line=$(wc -l < "$HOME/session.log")
callvk ShowVirtualKeyboard
sleep 1.2
[[ $(callvk IsVirtualKeyboardVisible) == 'b true' && $(area) == "$TEST_HEIGHT" ]]
callvk HideVirtualKeyboard
sleep .8
# Reject any intermediate resize or focus loss. Check bottom alignment and restore.
tail -n "+$((line+1))" "$HOME/session.log" | awk -v h="$TEST_HEIGHT" -v top="$height" '
    /js: EditorFrame/ {
        if ($4 != h || $5 != "true") bad=1
        if ($3+h == top) moved=1
        if (moved && $3 == 0) restored=1
    }
    END {exit (bad || !restored)}'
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
echo "PASS: Dock preserved focus and restored the work area"
