set -e
godot-game check
log=$(mktemp)
godot --headless --script res://tests/run.gd > "$log" 2>&1 || { cat "$log"; exit 1; }
cat "$log"
! grep -q "SCRIPT ERROR" "$log"
