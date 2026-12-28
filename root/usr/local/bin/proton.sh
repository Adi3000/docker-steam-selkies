#!/bin/bash

if [ -z "$1" ]; then
  echo "$0: No executable was given as argument" 1>&2
  exit 1
fi

if [ -f "$1" ]; then
  ls "$1"
fi

executable="$1"
executable_directory="${2:-$(dirname "$executable")}"

if [ -z "$STEAM_COMPAT_CLIENT_INSTALL_PATH" ]; then
  STEAM_COMPAT_CLIENT_INSTALL_PATH="$HOME"
  mkdir -p "$STEAM_COMPAT_CLIENT_INSTALL_PATH"
fi

if [ -z "$STEAM_COMPAT_DATA_PATH" ]; then
  STEAM_COMPAT_DATA_PATH="$HOME/.config/proton/prefix"
  mkdir -p "$STEAM_COMPAT_DATA_PATH"
fi

export STEAM_COMPAT_INSTALL_PATH="$executable_directory"
export STEAM_COMPAT_CLIENT_INSTALL_PATH
export STEAM_COMPAT_DATA_PATH

/opt/GE-Proton/proton run "$executable"