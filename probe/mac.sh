. "$(dirname "$0")/lib.sh"
PLAIN="$PATH"
brew install coreutils gnu-sed findutils grep gawk gnu-tar >/dev/null 2>&1
B="$(brew --prefix)/opt"
CORE="$B/coreutils/libexec/gnubin:$PLAIN"
ALL="$B/coreutils/libexec/gnubin:$B/gnu-sed/libexec/gnubin:$B/findutils/libexec/gnubin:$B/grep/libexec/gnubin:$B/gawk/libexec/gnubin:$B/gnu-tar/libexec/gnubin:$PLAIN"
sw_vers; uname -m
export GSTACK_SKIP_PLAYWRIGHT=1
prepare
(cd "$INSTALL" && ./setup --host claude) > "$RUNNER_TEMP/install.log" 2>&1; echo "old install: exit $? $(cat "$INSTALL/VERSION")"; tail -5 "$RUNNER_TEMP/install.log"
left() { find "$INSTALL" -name '*.gstack-presign.*' -not -path '*/node_modules/*' | wc -l | tr -d ' '; }
works() {
  for b in browse/dist/browse browse/dist/find-browse design/dist/design make-pdf/dist/pdf bin/gstack-global-discover; do
    "$INSTALL/$b" --version >/dev/null 2>&1 || { echo "$b: exit $?"; return 1; }
    codesign -dv "$INSTALL/$b" 2>&1 | grep -E 'flags=' | sed "s|^|$b: |"
    codesign --verify "$INSTALL/$b" 2>&1 || true
  done
}
export PATH="$CORE"; echo "stat is $(command -v stat): $(stat --version | head -1)"
upgrade released-with-gnu; # Stable: v1.115.0.0
check "without the fix the update fails (exit $rc) and leaves a backup ($(left))" [ "$rc" -ne 0 ]
follow_main; release "$FIX"; touch "$INSTALL/browse/src/cli.ts" # a release changes sources; force the compile
upgrade fix-with-gnu
check "with the fix the update finishes (exit $rc)" [ "$rc" -eq 0 ]
check "the install is at the fix" [ "$(git -C "$INSTALL" rev-parse HEAD)" = "$FIX" ]
check "no backups are left" [ "$(left)" = 0 ]
check "every program starts" works
# from the old release straight to the fix, no GNU tools, then every GNU tool with the automatic update
for how in plain all-gnu; do
  rm -rf "$INSTALL" "$HOME/.gstack"; release "$OLD"; git clone -q "$ORIGIN" "$INSTALL"
  export PATH="$PLAIN"
  (cd "$INSTALL" && ./setup --host claude) > "$RUNNER_TEMP/install.log" 2>&1 || bad "$how: old install"
  follow_main; release "$FIX"
  if [ "$how" = plain ]; then
    upgrade fix-plain; check "without GNU tools the update finishes (exit $rc)" [ "$rc" -eq 0 ]
  else
    export PATH="$ALL"; echo "sed: $(sed --version | head -1); find: $(find --version | head -1); date: $(date --version | head -1)"
    "$INSTALL/bin/gstack-config" set auto_upgrade true >/dev/null
    rm -f "$HOME/.gstack/.last-session-update"
    LOG="$HOME/.gstack/analytics/session-update.log"
    (cd "$RUNNER_TEMP" && bash "$INSTALL/bin/gstack-session-update")
    for _ in $(seq 1 300); do grep -qE ' (UPDATED|HELD|PULL_FAILED|SETUP_FAILED|MIGRATIONS_FAILED) ' "$LOG" 2>/dev/null && break; sleep 1; done
    cat "$LOG"
    check "with every GNU tool first the automatic update finishes" grep -q ' UPDATED ' "$LOG"
  fi
  check "$how: at the fix, no backups" [ "$(git -C "$INSTALL" rev-parse HEAD) $(left)" = "$FIX 0" ]
  check "$how: every program starts" works
done
exit $fail
