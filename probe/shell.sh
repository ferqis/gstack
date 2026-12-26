# Which Chromium follows Windows' (or macOS') proxy settings?
set -u
export PLOG="$RUNNER_TEMP/proxy.log" ; : > "$PLOG"
sed -n "/^cat > .*proxy.ts/,/^T$/p" "$(dirname "$0")/proxy.sh" > "$RUNNER_TEMP/mk.sh"; . "$RUNNER_TEMP/mk.sh"
bun install --frozen-lockfile 2>&1 | tail -1; bunx playwright install chromium 2>&1 | tail -2
bun "$RUNNER_TEMP/proxy.ts" & sleep 2
cat > shell.mjs <<'T'
import { chromium } from 'playwright'; import fs from 'fs'; import path from 'path';
const name = process.argv[2], P = process.env.PLOG;
const cases = { shell: { headless: true }, fullHeadless: { headless: true, channel: 'chromium' }, headed: { headless: false } };
for (const [k, o] of Object.entries(cases)) {
  fs.writeFileSync(P, ''); const nl = path.resolve(`net-${name}-${k}.json`);
  try {
    const b = await chromium.launch({ ...o, args: [`--log-net-log=${nl}`] }); const p = await b.newPage();
    const r = await p.goto('http://example.com/').catch(e => ({ status: () => String(e).slice(0, 80) }));
    const body = (await p.textContent('body').catch(() => '')).slice(0, 40).replace(/\s+/g, ' ');
    await b.close(); const n = fs.readFileSync(nl, 'utf8');
    const cfg = [...n.matchAll(/"(?:new_config|proxySettings|old_config|original|effective)":(\{[^{}]*\})/g)].map(m => m[0]).slice(0, 4);
    console.log(`RESULT ${name} ${k}: ${r.status()} body="${body}" proxy saw: ${JSON.stringify(fs.readFileSync(P, 'utf8').split('\n').filter(x => x.includes('example.com')))} config: ${cfg.join(' ')}`);
  } catch (e) { console.log(`RESULT ${name} ${k}: ${String(e).slice(0, 200)}`); }
}
T
case "$(uname -s)" in
  Darwin) networksetup -listallnetworkservices | tail -n +2 | while read -r s; do sudo networksetup -setwebproxy "$s" 127.0.0.1 8899; sudo networksetup -setsecurewebproxy "$s" 127.0.0.1 8899; done; scutil --proxy; node shell.mjs macos ;;
  *) K='HKCU\Software\Microsoft\Windows\CurrentVersion\Internet Settings'; export MSYS_NO_PATHCONV=1
    node shell.mjs none
    cat > set.ps1 <<'P'
param([string]$mode)
$k='HKCU:\Software\Microsoft\Windows\CurrentVersion\Internet Settings'
$c=(Get-ItemProperty "$k\Connections").DefaultConnectionSettings
Add-Type -Name W -Namespace N -MemberDefinition @'
[StructLayout(LayoutKind.Sequential, CharSet=CharSet.Unicode)] public struct O { public int dwOption; public IntPtr v; }
[StructLayout(LayoutKind.Sequential, CharSet=CharSet.Unicode)] public struct L { public int size; public IntPtr conn; public int count; public int err; public IntPtr opts; }
[DllImport("wininet.dll", CharSet=CharSet.Unicode, SetLastError=true)] public static extern bool InternetSetOptionW(IntPtr h, int o, ref L l, int n);
[DllImport("wininet.dll", CharSet=CharSet.Unicode, SetLastError=true)] public static extern bool InternetSetOptionW(IntPtr h, int o, IntPtr l, int n);
[StructLayout(LayoutKind.Sequential, CharSet=CharSet.Unicode)] public struct C { public bool a; public IntPtr u; public IntPtr p; public IntPtr b; }
[DllImport("winhttp.dll")] public static extern bool WinHttpGetIEProxyConfigForCurrentUser(ref C c);
'@
$flags = @{ manual = 3; both = 11 }[$mode]
$o1 = New-Object N.W+O; $o1.dwOption = 1; $o1.v = [IntPtr]$flags
$o2 = New-Object N.W+O; $o2.dwOption = 2; $o2.v = [Runtime.InteropServices.Marshal]::StringToHGlobalUni('127.0.0.1:8899')
$sz = [Runtime.InteropServices.Marshal]::SizeOf([type][N.W+O]); $buf = [Runtime.InteropServices.Marshal]::AllocHGlobal($sz * 2)
[Runtime.InteropServices.Marshal]::StructureToPtr($o1, $buf, $false); [Runtime.InteropServices.Marshal]::StructureToPtr($o2, [IntPtr]($buf.ToInt64() + $sz), $false)
$l = New-Object N.W+L; $l.size = [Runtime.InteropServices.Marshal]::SizeOf([type][N.W+L]); $l.count = 2; $l.opts = $buf
"set $mode : $([N.W]::InternetSetOptionW([IntPtr]::Zero, 75, [ref]$l, $l.size))"
[void][N.W]::InternetSetOptionW([IntPtr]::Zero, 39, [IntPtr]::Zero, 0); [void][N.W]::InternetSetOptionW([IntPtr]::Zero, 37, [IntPtr]::Zero, 0)
$c = New-Object N.W+C; [void][N.W]::WinHttpGetIEProxyConfigForCurrentUser([ref]$c)
"what Windows tells browsers: auto=$($c.a) proxy=$([Runtime.InteropServices.Marshal]::PtrToStringUni($c.p)) bypass=$([Runtime.InteropServices.Marshal]::PtrToStringUni($c.b))"
P
    for m in manual both; do powershell.exe -NoProfile -ExecutionPolicy Bypass -File set.ps1 $m; node shell.mjs $m; done ;;
esac
