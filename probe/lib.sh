# Throwaway: a real older install that updates. OLD, MAIN, FIX are commits.
set -uo pipefail
unset CI
export GSTACK_SKIP_COREUTILS=1
INSTALL="$HOME/.claude/skills/gstack"
ORIGIN="$RUNNER_TEMP/origin.git"
fail=0
ok() { echo "PROOF ok   $*"; }
bad() { echo "PROOF FAIL $*"; fail=1; }
check() { local what="$1"; shift; if "$@"; then ok "$what"; else bad "$what"; fi; }
has() { grep -qF -- "$1" "$2"; }
prepare() {
  git config --global user.email probe@gstack.test; git config --global user.name probe
  git clone -q --bare https://github.com/garrytan/gstack.git "$ORIGIN"
  git -C "$ORIGIN" config gc.auto 0
  git -C "$ORIGIN" fetch -q origin "$MAIN" "$FIX"
  release "$OLD"
  git clone -q "$ORIGIN" "$INSTALL"
}
# origin's main is now this commit; "stable" installs the released one instead
release() { git -C "$ORIGIN" update-ref refs/heads/main "$1"; }
follow_main() { "$INSTALL/bin/gstack-config" set update_channel main >/dev/null; }
upgrade() { # NAME: the command people's update runs
  echo "::group::$1"
  "$INSTALL/bin/gstack-upgrade" > "$RUNNER_TEMP/$1.log" 2>&1; rc=$?
  tail -n 60 "$RUNNER_TEMP/$1.log"; echo "exit $rc at $(git -C "$INSTALL" rev-parse HEAD) VERSION $(cat "$INSTALL/VERSION")"
  echo "::endgroup::"
}
