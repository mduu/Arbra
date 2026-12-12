#!/usr/bin/env bash
# Format all Swift sources in place with swift format.
set -euo pipefail
cd "$(dirname "$0")/.."
swift format format --in-place --recursive App AppIOS Helper Packages/MinaKit/Sources Packages/MinaKit/Tests Packages/MinaKit/Package.swift
echo "✅ Formatted"
