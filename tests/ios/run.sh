#!/usr/bin/env bash
# Tests the waiting list of the iPhone app. Needs Swift, but no iPhone and no simulator.
set -euo pipefail
cd "$(dirname "$0")/../.."
program=$(mktemp)
swiftc -swift-version 5 -strict-concurrency=minimal -o "$program" ios/Yules/Outbox.swift tests/ios/main.swift
"$program"
