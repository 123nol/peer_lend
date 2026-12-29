#!/usr/bin/env bash
# Exclude whole generated Dart file records before applying the floor.
set -euo pipefail

floor=60
awk '
  /^SF:/ { generated = ($0 ~ /\.(g|freezed)\.dart$/) }
  { record = record $0 "\n" }
  /^end_of_record$/ {
    if (!generated) printf "%s", record
    generated = 0
    record = ""
  }
' coverage/lcov.info > coverage/lcov.filtered.info

awk -F: -v floor="$floor" '
  $1 == "LH" { hits += $2 }
  $1 == "LF" { lines += $2 }
  END {
    if (!lines) {
      print "::error::No handwritten line coverage data found."
      exit 1
    }
    printf "%d of %d handwritten lines covered (%.1f%%)\n", hits, lines, 100 * hits / lines
    if (100 * hits < floor * lines) {
      printf "::error::Line coverage is below the required %d%%.\n", floor
      exit 1
    }
  }
' coverage/lcov.filtered.info
