#!/usr/bin/env bash
# Points THIS COPY of the code at the invented server (tests/screens/server.mjs) instead of the live one, and allows plain http for it.
# Only for the machines at GitHub: the changed files must never be committed or installed on a real phone.
set -euo pipefail
cd "$(dirname "$0")/../.."
[ "${CI:-}" = true ] || { echo "This changes the code. It is only meant for GitHub's machines (CI=true)."; exit 1; }
for file in web/api.js web/index.html ios/Shared/Server.swift app/src/main/java/com/yules/app/Outbox.kt app/src/main/java/com/yules/app/Store.kt; do
  perl -pi -e 's#https://[a-z]+\.supabase\.co#http://127.0.0.1:8787#g' "$file"
done
perl -pi -e 's/usesCleartextTraffic="false"/usesCleartextTraffic="true"/' app/src/main/AndroidManifest.xml
perl -0pi -e 's#</dict>\s*</plist>#<key>NSAppTransportSecurity</key><dict><key>NSAllowsLocalNetworking</key><true/><key>NSAllowsArbitraryLoads</key><true/></dict>\n</dict>\n</plist>#' ios/Support/App-Info.plist
if grep -rnE '[a-z]{20}\.supabase\.co' web ios app/src/main; then echo "The live address is still in there."; exit 1; fi
