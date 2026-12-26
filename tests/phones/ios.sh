#!/usr/bin/env bash
# Runs the real iPhone app and the real Watch app in simulators. Needs a Mac with Xcode, and prepare.sh first.
set -euo pipefail
cd "$(dirname "$0")/../.."
out=$PWD/phone-pictures; mkdir -p "$out"
app=com.falconomad.yules
pick() { xcrun simctl list devices available -j | python3 -c 'import json,sys; all=[d for r,l in sorted(json.load(sys.stdin)["devices"].items(), key=lambda r: [int(x) for x in r[0].split("-")[1:]]) if sys.argv[1] in r for d in l if sys.argv[2] in d["name"]]; print(all[-1]["udid"])' "$1" "$2"; }
phone=$(pick SimRuntime.iOS iPhone)
node tests/screens/server.mjs 8787 > "$out/server.txt" 2>&1 & server=$!
trap 'kill $server' EXIT
xcrun simctl boot "$phone" || true
# Signed for the simulator only, so that the app may use its keychain and its shared folder.
xcodebuild -quiet -project ios/Yules.xcodeproj -scheme Yules -destination "id=$phone" -configuration Debug -derivedDataPath build/ios CODE_SIGN_IDENTITY=- CODE_SIGN_STYLE=Manual DEVELOPMENT_TEAM= PROVISIONING_PROFILE_SPECIFIER= build
xcrun simctl bootstatus "$phone" -b > /dev/null
began=$(date '+%Y-%m-%d %H:%M:%S')
bad=0
# Right after its start, the simulator itself can need half a minute for its first question to any server. Its own browser goes first and shows how long,
# so that whatever is slow after that is slow because of Yules.
from=$SECONDS
xcrun simctl openurl "$phone" http://127.0.0.1:8787/auth/v1/user || true
until grep -q 'user asked' "$out/server.txt" || [ $((SECONDS - from)) -gt 120 ]; do sleep 1; done
echo "MEASURED the simulator's own browser reached the server after $((SECONDS - from)) seconds"
xcrun simctl terminate "$phone" com.apple.mobilesafari || true
# A test that gets stuck must not take the whole hour with it: it is ended, and shows where it was.
limit() { perl -e 'alarm shift; exec @ARGV or die' "$@"; }
for who in testHer testHim; do
  # Installed anew for each. Whoever used it before must be gone.
  xcrun simctl uninstall "$phone" $app
  xcrun simctl install "$phone" build/ios/Build/Products/Debug-iphonesimulator/Yules.app
  limit 780 xcodebuild -project tests/phones/ios/Taps.xcodeproj -scheme Taps -destination "id=$phone" -derivedDataPath build/taps -resultBundlePath "$out/$who.xcresult" -only-testing:Taps/Taps/$who test > "$out/$who.txt" 2>&1 || {
    bad=1
    xcrun simctl io "$phone" screenshot "$out/$who-at-the-end.png" > /dev/null 2>&1 || true
    echo "--- the test, last lines:"; tail -25 "$out/$who.txt" | cut -c1-240
    grep -A40 "There is no\|never got in" "$out/$who.txt" | head -60 || true
    # Did its questions arrive, and what does the phone's own network say?
    echo "--- the server, last questions:"; tail -25 "$out/server.txt"
    curl -s -o /dev/null -m 5 -w '--- the server answers this Mac with %{http_code} after %{time_total} seconds\n' -X OPTIONS http://127.0.0.1:8787/x || echo "--- the server doesn't answer this Mac"
    xcrun simctl spawn "$phone" log show --last 3m --style compact --predicate 'process CONTAINS "Networking" AND (eventMessage CONTAINS[c] "fail" OR eventMessage CONTAINS[c] "error" OR eventMessage CONTAINS "8787")' 2>/dev/null | cut -c1-260 | tail -40 || true
    # What is it doing at this moment?
    pid=$(pgrep -x Yules | head -1 || true); [ -n "$pid" ] && sample "$pid" 2 -file "$out/$who-sample.txt" > /dev/null 2>&1 && grep -m1 -A45 "Call graph" "$out/$who-sample.txt" || true
    xcrun simctl spawn "$phone" log show --last 3m --style compact --predicate 'process == "Yules" AND messageType >= 16' 2>/dev/null | cut -c1-240 | tail -40 || true
  }
  grep -E "Test Case|error:|There is no|crashed|MEASURED" "$out/$who.txt" | head -40 || true
  xcrun xcresulttool export attachments --path "$out/$who.xcresult" --output-path "$out/$who" > /dev/null || true
done
# The Watch app: signed out, hers before and after an answer, and his. It only shows the card its iPhone has left for it.
watch=$(pick SimRuntime.watchOS "Watch")
xcodebuild -quiet -project ios/Yules.xcodeproj -target YulesWatch -sdk watchsimulator -configuration Debug SYMROOT="$PWD/build/watch" OBJROOT="$PWD/build/watch-o" CODE_SIGN_IDENTITY=- CODE_SIGN_STYLE=Manual DEVELOPMENT_TEAM= PROVISIONING_PROFILE_SPECIFIER= build > "$out/watch.txt" 2>&1 || { tail -30 "$out/watch.txt"; bad=1; }
wapp=$app.watch
xcrun simctl boot "$watch" || true
xcrun simctl bootstatus "$watch" -b > /dev/null
xcrun simctl install "$watch" "$(ls -d build/watch/Debug-watchsimulator/YulesWatch.app)" || bad=1
xcrun simctl launch "$watch" $wapp || bad=1
sleep 12; xcrun simctl io "$watch" screenshot "$out/watch-1-nobody.png"
today=$(date +%Y-%m-%d)
base='"name":"Ana","isDone":false,"account":"a","got":[],"day":"'$today'"'
n=1
for card in '{"role":"her","mayAnswer":true,"mayStart":true,"to":"Tom",'"$base"'}' '{"role":"her","mayAnswer":true,"mayStart":false,"mood":"tired",'"$base"'}' '{"role":"him","mayAnswer":false,"mayStart":false,"mood":"happy","text":"Small things count double.","idea":"Ask about the best part of her day.",'"$base"'}'; do
  n=$((n + 1))
  xcrun simctl terminate "$watch" $wapp || true
  folder=$(xcrun simctl get_app_container "$watch" $wapp groups | awk '{print $NF}' | head -1)
  [ -n "$folder" ] && printf '%s' "$card" > "$folder/card.json" || { echo "FAIL  the Watch app has no folder of its own"; bad=1; }
  pid=$(xcrun simctl launch "$watch" $wapp | awk '{print $NF}')
  sleep 10; xcrun simctl io "$watch" screenshot "$out/watch-$n.png"
  kill -0 "$pid" 2>/dev/null || { echo "FAIL  the Watch app is gone (card $n)"; bad=1; }
done
xcrun simctl spawn "$phone" log show --start "$began" --style compact --predicate 'process == "Yules" OR eventMessage CONTAINS "WebContent"' > "$out/log.txt" 2>/dev/null || true
if grep -iE 'WebProcessProxy.*(didClose|crash)|processDidTerminate.*crash' "$out/log.txt" | head; then echo "      (the page was closed: see above)"; fi
if ls ~/Library/Logs/DiagnosticReports 2>/dev/null | grep -i yules; then echo "FAIL  a crash report"; cp ~/Library/Logs/DiagnosticReports/*ules* "$out/"; bad=1; fi
if grep '^!!' "$out/server.txt"; then echo "FAIL  the app asked something the server doesn't know"; bad=1; fi
[ "$(grep -c ' asked ' "$out/server.txt")" -gt 40 ] || { echo "FAIL  the app hardly ever reached the server: $(grep -c ' asked ' "$out/server.txt") questions"; bad=1; }
echo "$(grep -c ' asked ' "$out/server.txt") questions to the server"
[ $bad = 0 ] && echo "ok    iPhone"
exit $bad
