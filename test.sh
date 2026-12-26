set -e
godot-game check
logs=$(mktemp -d)
godot --headless --script res://tests/run.gd > "$logs/rules" 2>&1 || { cat "$logs/rules"; exit 1; }
cat "$logs/rules"

# 200 runs of 50 trees, shared between the processors.
shards=$(nproc)
pids=""
i=0
while [ "$i" -lt "$shards" ]; do
	godot --headless --script res://tests/courses.gd -- "$i" "$shards" > "$logs/courses$i" 2>&1 &
	pids="$pids $!"
	i=$((i + 1))
done
failed=0
for pid in $pids; do
	wait "$pid" || failed=1
done
grep -h FAIL "$logs"/courses* | head -20 || true
checked=$(awk '/^CHECKED/ { n += $2 } END { print n + 0 }' "$logs"/courses*)
echo "Checked $checked trees of 10000"
if [ "$failed" != 0 ] || [ "$checked" != 10000 ]; then
	exit 1
fi
! grep -q "SCRIPT ERROR" "$logs"/*
