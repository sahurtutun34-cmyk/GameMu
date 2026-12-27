#!/bin/bash
# Ставит APK в эмулятор, начинает новую игру, ходит и стреляет, сохраняет журнал.
P=com.personal.echoyar
mkdir -p emu
alive() { echo "$1: pid=$(adb shell pidof $P)" | tee -a emu/status.txt; adb exec-out screencap -p > "emu/$1.png"; }
adb shell wm size 1080x2400
adb shell settings put secure immersive_mode_confirmations confirmed
adb install -r test-x86.apk
adb logcat -c
adb shell monkey -p $P -c android.intent.category.LAUNCHER 1
sleep 40
alive 1_menu
adb shell input tap 456 543
sleep 5
alive 2_after_5s
sleep 10
alive 3_after_15s
# вперёд по улице
adb shell input swipe 300 800 300 550 9000
alive 4_walked
for i in 1 2 3 4 5; do adb shell input tap 2115 780; sleep 1; done
adb shell input swipe 1500 500 1900 500 800
sleep 20
alive 5_end
adb logcat -d -v time | grep -E "godot|Godot|FATAL|DEBUG|libc|AndroidRuntime|echoyar|lowmemory" | tail -1500 > emu/logcat.txt
