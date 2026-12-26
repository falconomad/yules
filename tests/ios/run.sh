#!/usr/bin/env bash
# Tests the waiting list of the iPhone app, and what it hands to the Watch. Needs Swift, but no iPhone and no simulator.
set -euo pipefail
cd "$(dirname "$0")/../.."
program=$(mktemp)
swiftc -swift-version 5 -strict-concurrency=minimal -o "$program" ios/Link/Plan.swift ios/Link/Card.swift ios/Link/Wrist.swift ios/Yules/Outbox.swift tests/ios/main.swift
"$program"
# What the iPhone hands to its Watch.
watch=$(mktemp -d)
cp tests/ios/watch.swift "$watch/main.swift"
swiftc -swift-version 5 -o "$program" ios/Link/Plan.swift ios/Link/Card.swift ios/Link/Wrist.swift ios/Yules/Outbox.swift "$watch/main.swift"
"$program"
# The privacy lock.
cp tests/ios/lock.swift "$watch/main.swift"
swiftc -swift-version 5 -o "$program" ios/Link/Lock.swift "$watch/main.swift"
"$program"
