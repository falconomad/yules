#!/usr/bin/env bash
# Runs the real Android app on a simulated phone: signs her in, then him, touches it thousands of times at random, turns it, leaves and comes back.
# Any crash, any "isn't responding", a page that dies and memory that keeps growing are failures. Needs prepare.sh first.
set -euo pipefail
cd "$(dirname "$0")/../.."
out=$PWD/phone-pictures; mkdir -p "$out"
app=com.yules.app
node tests/screens/server.mjs 8787 > "$out/server.txt" 2>&1 & server=$!
trap 'kill $server' EXIT
adb reverse tcp:8787 tcp:8787
adb install -r app/build/outputs/apk/debug/app-debug.apk
adb shell pm grant $app android.permission.POST_NOTIFICATIONS 2>/dev/null || true
# A small screen: here the 3D is drawn by the processor, and a large one would keep all of it busy.
adb shell wm size 480x1040; adb shell wm density 200
adb logcat -G 16M; adb logcat -c
# Who ended the app? Android remembers the reason. Without a crash it was ended from outside, for example because the page's engine was being updated.
why() {
  adb logcat -d -b crash | tail -60
  adb shell dumpsys activity exit-info $app 2>/dev/null | grep -E 'timestamp|reason|description|importance|pss' | head -24 || true
  adb logcat -d -b events | grep -E "am_(kill|proc_died|proc_start|crash|anr|low_memory|wtf).*($app|webview)|am_low_memory" | cut -c1-220 | tail -20 || true
  adb logcat -d | grep -E "Killing .*($app|webview)|Force stopping|lowmemorykiller|PackageManager.*(webview|yules)|WebViewUpdate|installPackage" | cut -c1-240 | tail -30 || true
}
alive() { adb shell pidof $app > /dev/null || { echo "FAIL  the app is gone $1"; why; exit 1; }; }
picture() { adb exec-out screencap -p > "$out/$1.png"; }
memory() { adb shell dumpsys meminfo $app | awk '/TOTAL PSS:|TOTAL:/ {for (i = 1; i <= NF; i++) if ($i ~ /^[0-9]+$/) {print $i; exit}} /^ *TOTAL +[0-9]/ {print $2; exit}' | head -1; }
# Tools like uiautomator can crash as well. Only what Android writes about Yules counts.
start() { timeout 90 adb shell am start -W -n $app/.Page | grep -E 'TotalTime|Error' || true; }
person() {      # name, what the phone has kept
  adb shell am force-stop $app
  adb shell pm clear $app > /dev/null
  sleep 3      # Android takes the old window away a moment later, and with it an app that was started too soon
  adb shell pm grant $app android.permission.POST_NOTIFICATIONS 2>/dev/null || true
  printf '%s' "<?xml version='1.0' encoding='utf-8' standalone='yes' ?><map>$2</map>" | adb shell "run-as $app sh -c 'mkdir -p shared_prefs && cat > shared_prefs/yules.xml'"
  start; sleep 15; alive "after opening ($1)"; picture "$1-1-open"
  local before after; before=$(memory)
  for round in 1 2 3 4; do
    adb shell monkey -p $app -s $((round * 77)) --ignore-timeouts --throttle 60 --pct-touch 72 --pct-motion 14 --pct-rotation 3 --pct-nav 0 --pct-majornav 5 --pct-syskeys 0 --pct-appswitch 4 --pct-anyevent 0 --pct-trackball 0 --pct-flip 0 --pct-pinchzoom 2 1200 > "$out/$1-monkey-$round.txt" 2>&1 \
      || { echo "FAIL  $1, round $round"; grep -E -A25 'CRASH|NOT RESPONDING' "$out/$1-monkey-$round.txt" | head -40; adb shell dumpsys dropbox --print data_app_anr 2>/dev/null | grep -m1 -A45 '^"main"' || true; picture "$1-failed"; exit 1; }
    # Google's own apps sometimes don't respond on such a slow phone. Only Yules counts.
    if grep -qE "(CRASH|NOT RESPONDING): $app" "$out/$1-monkey-$round.txt"; then
      adb logcat -d | grep -oE 'No 3D: [a-z0-9 ]+' | sort | uniq -c || true
      grep -m1 -A40 -E "(CRASH|NOT RESPONDING): $app" "$out/$1-monkey-$round.txt" || true
      adb shell dumpsys dropbox --print data_app_anr 2>/dev/null | grep -m1 -A45 '^"main"' || true; echo "FAIL  $1, round $round"; exit 1
    fi
    adb shell input keyevent HOME; sleep 2; start; sleep 3; alive "after coming back ($1)"; picture "$1-2-round-$round"
  done
  after=$(memory)
  # Did Android end it in between, and why?
  adb logcat -d -b events | grep -E "am_(kill|crash|proc_died|anr).*$app" | cut -c1-200 || true
  echo "$1: memory $before KB, after $((4 * 1200)) touches $after KB"
  [ "$after" -lt $((before * 2 + 100000)) ] || { echo "FAIL  the memory keeps growing"; exit 1; }
}
# A phone whose engine for pages hasn't been updated for years gets a sentence. Nothing more can be tested there.
start; sleep 15; alive "after the first opening"
adb shell uiautomator dump /sdcard/page.xml > /dev/null 2>&1 || true
if adb shell cat /sdcard/page.xml 2>/dev/null | grep -q "Please update"; then
  adb shell input keyevent HOME; sleep 2; start; sleep 5; alive "after coming back"; picture old-engine
  if adb logcat -d | grep -E 'Process: com\.yules|ANR in com.yules'; then exit 1; fi
  echo "ok    Android $(adb shell getprop ro.build.version.release), with an old engine"; exit 0
fi
person her '<string name="session">{"access":"a","refresh":"r","until":9000000000000,"id":"u1"}</string>'
person him "<string name=\"token\">\"$(printf 'a%.0s' $(seq 64))\"</string>"
adb logcat -d > "$out/log.txt"
grep -oE 'No 3D: [a-z0-9 ]+' "$out/log.txt" | sort | uniq -c || true      # which pages went on with painted figures, and why
if grep -E 'Renderer process .*(crash|gone)|Render process.*crash|Process: com\.yules|ANR in com.yules' "$out/log.txt"; then
  adb shell dumpsys package com.google.android.webview | grep -m1 versionName || true
  grep -E -B12 -A6 'Renderer process .*crash' "$out/log.txt" | cut -c1-220 | head -120
  # Which kind of end it was is in the first lines, and all of it in the engine's own report.
  adb logcat -d | grep -E 'Fatal signal|chromium.*(FATAL|OOM)|lowmemorykiller|SharedImage|onTrimMemory' | cut -c1-240 | tail -20 || true
  adb logcat -d -b crash | grep -v crashpad: | cut -c1-240 | head -60
  echo "The engine's report:"; adb logcat -d -b crash | grep crashpad: | sed 's/.*crashpad: //'
  echo "FAIL  see above"; exit 1
fi
if grep -E 'chromium.*(Uncaught|SyntaxError|TypeError)' "$out/log.txt"; then echo "FAIL  an error in the page"; exit 1; fi
if grep '^!!' "$out/server.txt"; then echo "FAIL  the app asked something the server doesn't know"; exit 1; fi
[ "$(grep -c ' asked ' "$out/server.txt")" -gt 40 ] || { echo "FAIL  the app hardly ever reached the server: $(grep -c ' asked ' "$out/server.txt") questions"; exit 1; }
echo "ok    Android $(adb shell getprop ro.build.version.release), $(grep -c ' asked ' "$out/server.txt") questions to the server"
