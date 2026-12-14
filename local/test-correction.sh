#!/bin/bash
set -euo pipefail
cd "$(dirname "$(realpath "$0")")/.."
export HOME=$(mktemp -d /tmp/kylin-correction.XXXXXXXX)
export XDG_CONFIG_HOME="$HOME/config" XDG_RUNTIME_DIR="$HOME/run"
export XDG_CACHE_HOME="$HOME/cache" XDG_DATA_HOME="$HOME/data"
export QT_QPA_PLATFORM=offscreen QT_IM_MODULE=compose QT_FORCE_STDERR_LOGGING=1
export QT_QUICK_BACKEND=software
unset DISPLAY WAYLAND_DISPLAY XAUTHORITY SESSION_MANAGER
mkdir -m700 "$XDG_RUNTIME_DIR"
rime="$XDG_DATA_HOME/fcitx5/rime"
mkdir -p "$rime/build" "$rime/cn_dicts"
touch "$rime/build/double_pinyin_mspy.schema.yaml"
cat > "$rime/cn_dicts/base.dict.yaml" <<'DICT'
你好	ni hao	332885
拟好	ni hao	80000
明天	ming tian	500300
中国	zhong guo	505879
输入法	shu ru fa	121505
谢谢	xie xie	500835
DICT

qt=$(qmake6 -query QT_HOST_LIBEXECS)
"$qt/moc" src/virtualkeyboard/doublepinyin.h -o "$HOME/moc.cpp"
"$qt/moc" test/correction/runner.cpp -o "$HOME/runner.moc"
"$qt/rcc" qml.qrc -o "$HOME/resources.cpp"
c++ -fPIC -Isrc -I"$HOME" test/correction/runner.cpp src/virtualkeyboard/doublepinyin.cpp \
    "$HOME/moc.cpp" "$HOME/resources.cpp" -o "$HOME/test" \
    $(pkg-config --cflags --libs Qt6QuickTest Qt6Quick Qt6Concurrent)
dbus-run-session -- "$HOME/test" -input test/correction
