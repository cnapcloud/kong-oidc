#!/bin/bash
set -e

# Define report file paths
export LUACOV_STATSFILE="/tmp/luacov.stats.out"
export LUACOV_REPORTFILE="/tmp/luacov.report.out"
export LUACOV_CONFIG="/tmp/luacov-config.lua"

# Write luacov config file
cat <<EOF >"$LUACOV_CONFIG"
return {
  statsfile = "$LUACOV_STATSFILE",
  reportfile = "$LUACOV_REPORTFILE"
}
EOF

# Run all test_*.lua files in test/unit, excluding test_utils.lua
for f in test/unit/test_*.lua; do
  if [[ "$f" != "test/unit/test_utils.lua" ]]; then
    (set -x
      lua -lluacov "$f" -o TAP --failure
    )
  fi
done

# Generate coverage report
luacov

# Output the report
cat "$LUACOV_REPORTFILE"