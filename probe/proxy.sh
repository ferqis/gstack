. "$(dirname "$0")/lib.sh"
prepare
(cd "$INSTALL" && ./setup --host claude) > "$RUNNER_TEMP/install.log" 2>&1; echo "old install: exit $? $(cat "$INSTALL/VERSION")"; tail -5 "$RUNNER_TEMP/install.log"
cat > "$RUNNER_TEMP/proxy.ts" <<'T'
// Logs every request it is asked to forward, answers plain http itself.
import { appendFileSync } from 'fs'; import http from 'http';
const log = (s: string) => appendFileSync(process.env.PLOG!, s + '\n');
const s = http.createServer((q, r) => { log(`${q.method} ${q.url}`); r.setHeader('content-type', 'text/html'); r.end('<p>through the system proxy</p>'); });
s.on('connect', (q, c) => { log(`CONNECT ${q.url}`); c.end('HTTP/1.1 502 no\r\n\r\n'); });
s.listen(8899, '127.0.0.1');
T
export PLOG="$RUNNER_TEMP/proxy.log"; : > "$PLOG"
bun "$RUNNER_TEMP/proxy.ts" & sleep 2
case "$(uname -s)" in
  Darwin) SVC=$(networksetup -listnetworkserviceorder | sed -n 's/^([0-9]*) //p' | head -1); networksetup -listallnetworkservices
    networksetup -listallnetworkservices | tail -n +2 | while read -r s; do sudo networksetup -setwebproxy "$s" 127.0.0.1 8899; sudo networksetup -setsecurewebproxy "$s" 127.0.0.1 8899; done; scutil --proxy ;;
  *) K='HKCU\Software\Microsoft\Windows\CurrentVersion\Internet Settings'
    MSYS_NO_PATHCONV=1 reg add "$K" /v ProxyEnable /t REG_DWORD /d 1 /f; MSYS_NO_PATHCONV=1 reg add "$K" /v ProxyServer /t REG_SZ /d 127.0.0.1:8899 /f ;;
esac
visit() { # NAME ENV...: a fresh browse daemon opens a page; what it says and where the traffic went
  local n="$1"; shift; : > "$PLOG"
  mkdir -p "$RUNNER_TEMP/$n"; cd "$RUNNER_TEMP/$n"; git init -q .
  env "$@" "$INSTALL/browse/dist/browse" goto http://example.com/ > out.log 2>&1; echo "exit $?" >> out.log
  env "$@" "$INSTALL/browse/dist/browse" text >> out.log 2>&1
  echo "--- $n: $*"; cat out.log; echo "proxy saw:"; grep example.com "$PLOG"
}
stop() { env "$@" "$INSTALL/browse/dist/browse" stop >/dev/null 2>&1; }
through() { grep -q example.com "$PLOG"; }
visit old HTTPS_PROXY=ftp://proxy.corp:21
check "before: the traffic goes through the system proxy" through
check "before: browse says it connects directly" has "browse connects directly" out.log
stop HTTPS_PROXY=ftp://proxy.corp:21
cd "$RUNNER_TEMP"; release "$FIX"; upgrade fix; check "the update finishes (exit $rc)" [ "$rc" -eq 0 ]
visit new HTTPS_PROXY=ftp://proxy.corp:21
check "after: the traffic still goes through the system proxy" through
check "after: browse says the system proxy settings apply" has "browse sets no proxy and the system proxy settings still apply" out.log
env BROWSE_PROXY_URL=direct "$INSTALL/browse/dist/browse" text > mismatch.log 2>&1; cat mismatch.log
check "after: the running daemon is described truthfully" has "daemon:  the system proxy settings" mismatch.log
stop HTTPS_PROXY=ftp://proxy.corp:21
visit direct BROWSE_PROXY_URL=direct HTTPS_PROXY=ftp://proxy.corp:21
check "after: BROWSE_PROXY_URL=direct avoids the system proxy" bash -c "! grep -q example.com '$PLOG'"
check "after: and the page opened" has "exit 0" out.log
stop BROWSE_PROXY_URL=direct
exit $fail
