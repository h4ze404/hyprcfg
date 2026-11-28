#!/usr/bin/env bash
# Export the Xcursor theme through X resources for XWayland clients
# (Chromium/CEF and other apps that don't read XCURSOR_THEME directly).
set -u

for _ in $(seq 1 50); do
    [ -S /tmp/.X11-unix/X0 ] && break
    sleep 0.2
done

export DISPLAY=:0
xprop -root -f RESOURCE_MANAGER 8s -set RESOURCE_MANAGER \
    'Xcursor.theme: Bibata-Modern-Ice
Xcursor.size: 24'
