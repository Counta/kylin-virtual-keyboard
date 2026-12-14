#!/bin/sh
set -eu
cd "$(dirname "$0")"
c++ -std=c++20 -O2 -Wall -Wextra -fPIC main.cpp -o "${1:?output path required}" \
  $(pkg-config --cflags --libs Qt6Widgets Qt6DBus xcb xcb-shape) -lLayerShellQtInterface
