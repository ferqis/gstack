. "$(dirname "$0")/lib.sh"
cmd //c ver; uname -s
prepare
CODEX="$HOME/.codex/skills/gstack"
(cd "$INSTALL" && ./setup --host claude && ./setup --host codex) > "$RUNNER_TEMP/install.log" 2>&1; echo "old install: exit $? $(cat "$INSTALL/VERSION")"; tail -5 "$RUNNER_TEMP/install.log"
PNG="$INSTALL/extension/icons/icon-128.png"
board() { # DIR DESIGN: a board opened the way the design skills do
  mkdir -p "$1" && cd "$1" && git init -q .
  "$2" compare --images "$(cygpath -m "$PNG")" --output "$(cygpath -m "$1")/board.html" --serve > "$1/out.log" 2>&1 & 
  sleep 12; cat "$1/out.log"; cd "$RUNNER_TEMP"
}
running() { powershell.exe -NoProfile -Command "Get-CimInstance Win32_Process | Where-Object { \$_.ExecutablePath -like '*gstack*' -or \$_.CommandLine -like '*server-node*' } | ForEach-Object { \"\$(\$_.ProcessId) \$(\$_.ExecutablePath) \$(\$_.CommandLine)\".Substring(0, [Math]::Min(200, \"\$(\$_.ProcessId) \$(\$_.ExecutablePath) \$(\$_.CommandLine)\".Length)) }"; }
answers() { local p; p=$(sed -n 's/.*"port"[: ]*\([0-9]*\).*/\1/p' "$1/.gstack/design.json" 2>/dev/null | head -1); [ -n "$p" ] || { ls -la "$1/.gstack"; return 1; }; curl -fsS --max-time 5 "http://127.0.0.1:$p/health"; echo; }
aside() { find "$INSTALL/.gstack/old-programs" "$HOME/.codex/skills" \( -name '*.exe' -path '*old*' \) 2>/dev/null; }
A="$RUNNER_TEMP/a"; C="$RUNNER_TEMP/c"
board "$A" "$INSTALL/design/dist/design"
board "$C" "$CODEX/design/dist/design"
mkdir -p "$RUNNER_TEMP/b" && cd "$RUNNER_TEMP/b" && git init -q . && "$INSTALL/browse/dist/browse" goto https://example.com; cd "$RUNNER_TEMP"
running
echo "--- primitives on a running program"
E1="$INSTALL/design/dist/design.exe"
( : >> "$E1" ) 2>&1 && echo "append: opened" || echo "append: refused"
before=$("$INSTALL/browse/dist/browse" --version)
upgrade released # Stable: v1.115.0.0
check "without the fix the update fails (exit $rc)" [ "$rc" -ne 0 ]
follow_main; release "$FIX"; upgrade fix
check "with the fix the update finishes (exit $rc)" [ "$rc" -eq 0 ]
check "the install is at the fix" [ "$(git -C "$INSTALL" rev-parse HEAD)" = "$FIX" ]
for d in "$INSTALL/design/dist/design" "$CODEX/design/dist/design" "$INSTALL/browse/dist/browse" "$CODEX/browse/dist/browse"; do
  check "$d is the new program" [ "$("$d" --version | tr -d '\r')" = "$FIX" ]
done
check "Claude's old board still answers" answers "$A"
check "Codex's old board still answers" answers "$C"
echo "set aside:"; aside; running
check "it says an old program is still open" has "still open" "$RUNNER_TEMP/fix.log"
echo "--- recycle bin"; powershell.exe -NoProfile -Command "Get-ChildItem -Force -Recurse 'C:\\\$Recycle.Bin','D:\\\$Recycle.Bin' -ErrorAction SilentlyContinue | Where-Object Length -gt 1MB | ForEach-Object { \"\$(\$_.FullName) \$(\$_.Length)\" }"
powershell.exe -NoProfile -Command "Get-Process design -ErrorAction SilentlyContinue | Stop-Process -Force"; sleep 3
NEXT=$(git -C "$ORIGIN" commit-tree -p "$FIX" -m next "$FIX^{tree}")
release "$NEXT"; touch "$INSTALL/design/src/cli.ts"; upgrade next
check "the next update finishes (exit $rc)" [ "$rc" -eq 0 ]
echo "set aside:"; aside
check "the next update deletes the old files" [ -z "$(aside)" ]
check "and says nothing about an open program" bash -c "! grep -q 'still open' '$RUNNER_TEMP/next.log'"
exit $fail
