#requires -Version 5.1
[CmdletBinding()]
param(
    [int]$Port = 8085
)

$ErrorActionPreference = 'Stop'

Add-Type -AssemblyName System.Drawing
Add-Type -AssemblyName Microsoft.VisualBasic

$ScriptRoot = Split-Path -Parent $MyInvocation.MyCommand.Path
$PasswordFile = Join-Path $ScriptRoot 'password.hash'
$ThumbCache = Join-Path $env:TEMP 'PCLinkerThumbs'
if (-not (Test-Path -LiteralPath $ThumbCache)) {
    New-Item -ItemType Directory -Path $ThumbCache -Force | Out-Null
}

function Initialize-Password {
    if (Test-Path -LiteralPath $PasswordFile) { return }

    Write-Host ''
    Write-Host "SUMAN's PC - first run setup" -ForegroundColor Cyan
    Write-Host 'Set the password you will enter once in the phone app.' -ForegroundColor Gray

    $plain = ''
    while ($plain.Length -lt 4) {
        $secure = Read-Host 'Password (at least 4 characters)' -AsSecureString
        $bstr = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($secure)
        try {
            $plain = [Runtime.InteropServices.Marshal]::PtrToStringAuto($bstr)
        }
        finally {
            [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($bstr)
        }
        if ($plain.Length -lt 4) {
            Write-Host 'Use at least 4 characters.' -ForegroundColor Yellow
        }
    }

    $salt = New-Object byte[] 16
    $rng = [Security.Cryptography.RandomNumberGenerator]::Create()
    $rng.GetBytes($salt)
    $rng.Dispose()

    $iterations = 100000
    $kdf = New-Object Security.Cryptography.Rfc2898DeriveBytes($plain, $salt, $iterations)
    $hash = $kdf.GetBytes(32)
    $kdf.Dispose()

    $line = "$iterations`:$([Convert]::ToBase64String($salt))`:$([Convert]::ToBase64String($hash))"
    Set-Content -LiteralPath $PasswordFile -Value $line -Encoding ASCII
    Write-Host 'Password saved to password.hash. Delete that file and restart to change it.' -ForegroundColor Green
    Write-Host ''
}

$BaseCss = @'
:root {
  --bg: #05070c;
  --panel: #0b111a;
  --panel2: #0e1622;
  --line: rgba(255,255,255,.08);
  --text: #f8fafc;
  --muted: #94a3b8;
  --sky: #38bdf8;
  --sky2: #0ea5e9;
  --green: #35d05a;
  --danger: #f87171;
}
* { box-sizing: border-box; -webkit-tap-highlight-color: transparent; }
html, body { margin: 0; padding: 0; background: var(--bg); color: var(--text); font-family: Inter, system-ui, -apple-system, "Segoe UI", Roboto, Arial, sans-serif; }
body { min-height: 100vh; overflow-x: hidden; }
a { color: inherit; text-decoration: none; }
button, input, select { font: inherit; }
button { cursor: pointer; }
.ic { width: 20px; height: 20px; display: block; flex: none; }
.topbar { position: sticky; top: 0; z-index: 50; height: 58px; display: flex; align-items: center; justify-content: space-between; padding: 0 16px; background: rgba(5,7,12,.86); backdrop-filter: blur(18px); border-bottom: 1px solid var(--line); }
.brand { display: flex; align-items: center; gap: 9px; font-family: Arimo, Inter, system-ui, sans-serif; font-size: 19px; font-weight: 600; letter-spacing: -.02em; }
.brand svg { border-radius: 50%; box-shadow: 0 0 22px rgba(53,208,90,.18); }
.top-actions { display: flex; align-items: center; gap: 8px; }
.icon-btn { width: 40px; height: 40px; display: inline-flex; align-items: center; justify-content: center; border: 1px solid var(--line); background: rgba(255,255,255,.03); color: #cbd5e1; border-radius: 999px; }
.icon-btn:hover, .icon-btn:active { color: #fff; background: rgba(255,255,255,.08); }
.home { max-width: 900px; margin: 0 auto; padding: 28px 16px 80px; }
.eyebrow { margin: 0 0 8px; color: #7dd3fc; font-size: 11px; font-weight: 700; letter-spacing: .18em; text-transform: uppercase; }
.home-title { margin: 0; font-family: Arimo, Inter, sans-serif; font-size: 34px; line-height: 1.05; letter-spacing: -.03em; font-weight: 600; }
.home-sub { margin: 10px 0 24px; color: var(--muted); font-size: 14px; line-height: 1.6; max-width: 52ch; }
.drive-grid { display: grid; gap: 12px; }
@media (min-width: 680px) { .drive-grid { grid-template-columns: repeat(2, minmax(0, 1fr)); } }
.drive-card { display: flex; align-items: center; gap: 14px; padding: 16px; border: 1px solid var(--line); border-radius: 20px; background: linear-gradient(145deg, rgba(255,255,255,.055), rgba(255,255,255,.018)); transition: border-color .2s, transform .2s; }
.drive-card:active { transform: scale(.99); }
.drive-card:hover { border-color: rgba(125,211,252,.35); }
.drive-icon { width: 46px; height: 46px; flex: none; display: flex; align-items: center; justify-content: center; border-radius: 14px; background: rgba(56,189,248,.12); border: 1px solid rgba(56,189,248,.24); color: #7dd3fc; font-weight: 700; font-size: 13px; letter-spacing: .04em; }
.drive-info { flex: 1; min-width: 0; }
.drive-name { font-size: 15px; font-weight: 600; white-space: nowrap; overflow: hidden; text-overflow: ellipsis; }
.drive-meta { margin-top: 3px; color: var(--muted); font-size: 12px; }
.bar { height: 5px; border-radius: 999px; background: rgba(255,255,255,.08); margin-top: 10px; overflow: hidden; }
.bar > i { display: block; height: 100%; border-radius: inherit; background: linear-gradient(90deg, #0ea5e9, #38bdf8); }
.drive-arrow { color: #64748b; }
.tips { margin-top: 24px; padding: 18px; border: 1px solid var(--line); border-radius: 20px; background: rgba(255,255,255,.02); color: var(--muted); font-size: 13px; line-height: 1.65; }
.tips strong { color: #e2e8f0; display: block; margin-bottom: 6px; font-size: 13px; }
.tips ul { margin: 0; padding-left: 18px; }
.tips li { margin: 3px 0; }
.pathbar { position: sticky; top: 58px; z-index: 45; display: flex; align-items: center; gap: 8px; padding: 8px 12px; background: rgba(5,7,12,.86); backdrop-filter: blur(18px); border-bottom: 1px solid var(--line); }
.back-btn { width: 36px; height: 36px; flex: none; display: inline-flex; align-items: center; justify-content: center; border: 1px solid var(--line); border-radius: 999px; color: #e2e8f0; background: rgba(255,255,255,.03); }
.crumbs { display: flex; align-items: center; gap: 4px; overflow-x: auto; white-space: nowrap; scrollbar-width: none; padding: 2px 0; }
.crumbs::-webkit-scrollbar { display: none; }
.crumb { padding: 5px 8px; border-radius: 8px; color: var(--muted); font-size: 12.5px; }
.crumb:hover { background: rgba(255,255,255,.06); color: #fff; }
.crumb.current { color: #e2e8f0; font-weight: 600; }
.crumb-sep { color: #475569; font-size: 12px; }
.content { max-width: 1100px; margin: 0 auto; padding: 14px 14px 110px; }
.toolbar { display: flex; flex-direction: column; gap: 10px; margin-bottom: 14px; }
.search-form { position: relative; display: flex; align-items: center; }
.search-ico { position: absolute; left: 14px; color: #64748b; pointer-events: none; display: flex; }
.search-input { width: 100%; height: 46px; padding: 0 14px 0 42px; border-radius: 14px; border: 1px solid var(--line); background: rgba(255,255,255,.035); color: var(--text); outline: none; font-size: 15px; }
.search-input::placeholder { color: #64748b; }
.search-input:focus { border-color: rgba(56,189,248,.55); box-shadow: 0 0 0 3px rgba(56,189,248,.12); }
.tool-row { display: flex; flex-wrap: wrap; align-items: center; gap: 8px; }
.seg { display: flex; padding: 3px; border: 1px solid var(--line); border-radius: 12px; background: rgba(255,255,255,.025); gap: 2px; }
.tool-btn { display: inline-flex; align-items: center; justify-content: center; gap: 6px; height: 38px; padding: 0 11px; border: 1px solid var(--line); border-radius: 12px; background: rgba(255,255,255,.03); color: #cbd5e1; font-size: 12.5px; font-weight: 600; }
.tool-btn:hover, .tool-btn:active { color: #fff; background: rgba(255,255,255,.075); }
.tool-btn.active { color: #04121f; background: #7dd3fc; border-color: transparent; }
.tool-btn.primary { color: #04121f; background: var(--sky); border-color: transparent; }
.tool-btn.primary:hover { background: #7dd3fc; }
.seg .tool-btn { height: 32px; border: 0; background: transparent; padding: 0 9px; }
.seg .tool-btn.active { background: rgba(56,189,248,.2); color: #bae6fd; }
.select { height: 38px; padding: 0 30px 0 12px; border-radius: 12px; border: 1px solid var(--line); background-color: rgba(255,255,255,.03); color: #cbd5e1; font-size: 12.5px; font-weight: 600; outline: none; appearance: none; -webkit-appearance: none; background-image: url("data:image/svg+xml,%3Csvg xmlns='http://www.w3.org/2000/svg' width='12' height='12' viewBox='0 0 24 24' fill='none' stroke='%2394a3b8' stroke-width='2'%3E%3Cpath d='M6 9l6 6 6-6'/%3E%3C/svg%3E"); background-repeat: no-repeat; background-position: right 10px center; }
.results-head { display: flex; flex-direction: column; gap: 4px; margin: 4px 2px 14px; }
.results-title { margin: 0; font-family: Arimo, Inter, sans-serif; font-size: 21px; font-weight: 600; letter-spacing: -.02em; }
.results-sub { margin: 0; color: var(--muted); font-size: 12.5px; word-break: break-word; }
.gallery { display: grid; grid-template-columns: repeat(2, minmax(0, 1fr)); gap: 10px; }
@media (min-width: 720px) { .gallery { grid-template-columns: repeat(auto-fill, minmax(165px, 1fr)); gap: 12px; } }
.card { position: relative; border: 1px solid var(--line); border-radius: 16px; overflow: hidden; background: var(--panel); transition: border-color .18s, box-shadow .18s, transform .18s; outline: none; }
.card:hover { border-color: rgba(255,255,255,.18); }
.card:focus-visible { box-shadow: 0 0 0 2px rgba(56,189,248,.6); }
.card.selected { border-color: rgba(56,189,248,.75); box-shadow: 0 0 0 2px rgba(56,189,248,.25); }
.thumb { position: relative; aspect-ratio: 1 / 1; background: linear-gradient(145deg, #101b2a, #070b12); overflow: hidden; display: flex; align-items: center; justify-content: center; }
.thumb img, .thumb canvas { width: 100%; height: 100%; object-fit: cover; display: block; }
.thumb .thumb-fallback { position: absolute; inset: 0; display: flex; align-items: center; justify-content: center; font-family: Arimo, Inter, sans-serif; font-size: 20px; font-weight: 700; letter-spacing: .08em; color: rgba(255,255,255,.75); }
.folder-tile { color: #7dd3fc; background: radial-gradient(circle at 30% 25%, rgba(56,189,248,.22), rgba(7,11,18,.9) 65%); }
.folder-tile .ic { width: 42px; height: 42px; }
.ext-tile { color: #e2e8f0; }
.ext-tile .ext-label { font-family: Arimo, Inter, sans-serif; font-size: 15px; font-weight: 700; letter-spacing: .08em; padding: 8px 10px; border-radius: 10px; border: 1px solid rgba(255,255,255,.14); background: rgba(255,255,255,.06); }
.ext-tile.kind-pdf { background: radial-gradient(circle at 30% 25%, rgba(248,113,113,.25), rgba(7,11,18,.9) 65%); }
.ext-tile.kind-doc { background: radial-gradient(circle at 30% 25%, rgba(96,165,250,.25), rgba(7,11,18,.9) 65%); }
.ext-tile.kind-archive { background: radial-gradient(circle at 30% 25%, rgba(251,191,36,.22), rgba(7,11,18,.9) 65%); }
.ext-tile.kind-audio { background: radial-gradient(circle at 30% 25%, rgba(167,139,250,.25), rgba(7,11,18,.9) 65%); }
.play-badge { position: absolute; left: 50%; top: 50%; transform: translate(-50%, -50%); width: 42px; height: 42px; border-radius: 999px; display: flex; align-items: center; justify-content: center; background: rgba(5,7,12,.62); border: 1px solid rgba(255,255,255,.22); color: #fff; backdrop-filter: blur(6px); pointer-events: none; }
.card-body { padding: 9px 10px 11px; }
.file-name { font-size: 12.5px; font-weight: 600; line-height: 1.35; color: #f1f5f9; display: -webkit-box; -webkit-line-clamp: 2; -webkit-box-orient: vertical; overflow: hidden; word-break: break-word; }
.file-meta { margin-top: 4px; color: #7c8da5; font-size: 11px; line-height: 1.35; display: flex; flex-wrap: wrap; align-items: center; gap: 5px; }
.badge { display: inline-flex; align-items: center; padding: 2px 6px; border-radius: 999px; background: rgba(148,163,184,.16); color: #cbd5e1; font-size: 9.5px; font-weight: 700; letter-spacing: .05em; text-transform: uppercase; }
.hint { margin-top: 5px; color: #7dd3fc; font-size: 10.5px; line-height: 1.35; word-break: break-word; }
.card-menu { position: absolute; top: 7px; right: 7px; width: 32px; height: 32px; border-radius: 999px; border: 1px solid rgba(255,255,255,.16); background: rgba(5,7,12,.7); color: #fff; display: flex; align-items: center; justify-content: center; backdrop-filter: blur(8px); z-index: 2; }
.card-menu .ic { width: 17px; height: 17px; }
.check { position: absolute; top: 8px; left: 8px; width: 22px; height: 22px; border-radius: 999px; border: 2px solid rgba(255,255,255,.7); background: rgba(5,7,12,.5); display: flex; align-items: center; justify-content: center; color: transparent; z-index: 3; opacity: 0; transition: opacity .15s, background .15s; }
.check .ic { width: 13px; height: 13px; }
.gallery.selecting .check { opacity: 1; }
.card.selected .check { background: var(--sky); border-color: var(--sky); color: #04121f; opacity: 1; }
.gallery.list { grid-template-columns: 1fr; gap: 8px; }
.gallery.list .card { display: flex; align-items: center; gap: 11px; padding: 8px; border-radius: 15px; }
.gallery.list .thumb { width: 62px; height: 62px; flex: 0 0 62px; aspect-ratio: auto; border-radius: 11px; }
.gallery.list .folder-tile .ic { width: 27px; height: 27px; }
.gallery.list .ext-tile .ext-label { font-size: 11px; padding: 5px 6px; }
.gallery.list .card-body { flex: 1; min-width: 0; padding: 0; }
.gallery.list .file-name { -webkit-line-clamp: 1; font-size: 13px; }
.gallery.list .hint { margin-top: 3px; }
.gallery.list .card-menu { position: static; margin-left: auto; flex: none; }
.gallery.list .check { top: 50%; left: 8px; transform: translateY(-50%); }
.empty { display: flex; flex-direction: column; align-items: center; justify-content: center; text-align: center; padding: 56px 20px; border: 1px dashed rgba(255,255,255,.12); border-radius: 22px; color: var(--muted); }
.empty-icon { width: 58px; height: 58px; border-radius: 18px; display: flex; align-items: center; justify-content: center; background: rgba(56,189,248,.1); color: #7dd3fc; margin-bottom: 14px; }
.empty-icon .ic { width: 28px; height: 28px; }
.empty h2 { margin: 0 0 6px; color: #e2e8f0; font-family: Arimo, Inter, sans-serif; font-size: 19px; }
.empty p { margin: 0 0 16px; font-size: 13px; line-height: 1.6; max-width: 36ch; }
.btn { display: inline-flex; align-items: center; justify-content: center; gap: 7px; height: 42px; padding: 0 16px; border-radius: 999px; border: 1px solid var(--line); background: rgba(255,255,255,.04); color: #e2e8f0; font-size: 13px; font-weight: 600; }
.btn-primary { background: var(--sky); border-color: transparent; color: #04121f; }
.btn-ghost { background: rgba(255,255,255,.03); }
.btn-danger { background: rgba(248,113,113,.15); border-color: rgba(248,113,113,.4); color: #fca5a5; }
.bottom-bar { position: fixed; left: 50%; bottom: 16px; transform: translate(-50%, 140%); z-index: 70; display: flex; align-items: center; gap: 8px; padding: 8px 10px 8px 16px; border: 1px solid rgba(255,255,255,.12); border-radius: 999px; background: rgba(11,17,26,.94); backdrop-filter: blur(18px); box-shadow: 0 18px 50px rgba(0,0,0,.5); transition: transform .22s ease; max-width: calc(100vw - 24px); }
.bottom-bar.show { transform: translate(-50%, 0); }
.bottom-bar span { font-size: 12.5px; color: #cbd5e1; white-space: nowrap; }
.bottom-bar .btn { height: 36px; padding: 0 12px; font-size: 12px; }
@media (max-width: 420px) { .bottom-bar { gap: 5px; padding-left: 12px; } .bottom-bar span { display: none; } }
.modal-backdrop { position: fixed; inset: 0; z-index: 200; display: none; align-items: center; justify-content: center; padding: 18px; background: rgba(0,0,0,.7); backdrop-filter: blur(6px); }
.modal-backdrop.open { display: flex; }
.modal { width: min(92vw, 400px); background: var(--panel); border: 1px solid rgba(255,255,255,.1); border-radius: 22px; padding: 20px; box-shadow: 0 24px 80px rgba(0,0,0,.55); }
.modal h3 { margin: 0 0 6px; font-family: Arimo, Inter, sans-serif; font-size: 19px; font-weight: 600; letter-spacing: -.01em; }
.modal p { margin: 0 0 14px; color: var(--muted); font-size: 13px; line-height: 1.55; word-break: break-word; }
.modal input { width: 100%; height: 46px; padding: 0 13px; margin-bottom: 16px; border-radius: 12px; border: 1px solid rgba(255,255,255,.14); background: #070b12; color: #fff; outline: none; font-size: 15px; }
.modal input:focus { border-color: rgba(56,189,248,.6); box-shadow: 0 0 0 3px rgba(56,189,248,.12); }
.modal-actions { display: flex; justify-content: flex-end; gap: 8px; }
.sheet { width: min(92vw, 420px); align-self: flex-end; margin-bottom: 14px; background: var(--panel); border: 1px solid rgba(255,255,255,.1); border-radius: 24px; padding: 8px; box-shadow: 0 24px 80px rgba(0,0,0,.55); }
.sheet-title { padding: 12px 14px 8px; color: var(--muted); font-size: 12px; word-break: break-word; }
.sheet button { width: 100%; display: flex; align-items: center; gap: 12px; padding: 14px; border: 0; border-radius: 14px; background: transparent; color: #f1f5f9; font-size: 15px; text-align: left; }
.sheet button:hover, .sheet button:active { background: rgba(255,255,255,.06); }
.sheet button.danger { color: #fca5a5; }
.sheet button .ic { color: #7dd3fc; }
.sheet button.danger .ic { color: #fca5a5; }
.toast { position: fixed; left: 50%; top: 72px; transform: translate(-50%, -18px); z-index: 300; max-width: calc(100vw - 32px); padding: 10px 16px; border-radius: 999px; border: 1px solid rgba(255,255,255,.12); background: rgba(11,17,26,.96); color: #e2e8f0; font-size: 12.5px; box-shadow: 0 14px 40px rgba(0,0,0,.45); opacity: 0; pointer-events: none; transition: opacity .2s, transform .2s; }
.toast.show { opacity: 1; transform: translate(-50%, 0); }
.toast.error { border-color: rgba(248,113,113,.4); color: #fca5a5; }
.transfer-tray { position: fixed; left: 50%; bottom: 78px; transform: translate(-50%, 20px); z-index: 150; width: min(92vw, 420px); display: none; flex-direction: column; gap: 8px; padding: 10px; border: 1px solid rgba(255,255,255,.1); border-radius: 18px; background: rgba(11,17,26,.96); backdrop-filter: blur(18px); box-shadow: 0 18px 50px rgba(0,0,0,.5); }
.transfer-tray.show { display: flex; }
.transfer-item { padding: 9px 10px; border-radius: 12px; background: rgba(255,255,255,.035); }
.transfer-row { display: flex; justify-content: space-between; gap: 10px; font-size: 12px; color: #e2e8f0; }
.transfer-row span:first-child { overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
.transfer-pct { color: var(--muted); flex: none; }
.transfer-bar { height: 4px; margin-top: 7px; border-radius: 999px; background: rgba(255,255,255,.08); overflow: hidden; }
.transfer-bar i { display: block; height: 100%; width: 0; border-radius: inherit; background: var(--sky); transition: width .15s; }
.transfer-item.done .transfer-bar i { background: var(--green); }
.transfer-item.error .transfer-bar i { background: var(--danger); }
body.viewer-open { overflow: hidden; }
.viewer { position: fixed; inset: 0; z-index: 250; display: none; flex-direction: column; background: #000; }
.viewer.open { display: flex; }
.viewer-top { position: absolute; top: 0; left: 0; right: 0; z-index: 2; display: flex; align-items: center; justify-content: space-between; padding: 14px 16px; background: linear-gradient(180deg, rgba(0,0,0,.75), transparent); }
.viewer-counter { font-size: 12px; color: #e2e8f0; letter-spacing: .08em; }
.viewer-close { width: 42px; height: 42px; border-radius: 999px; border: 1px solid rgba(255,255,255,.2); background: rgba(0,0,0,.45); color: #fff; display: flex; align-items: center; justify-content: center; }
.viewer-stage { flex: 1; display: flex; align-items: center; justify-content: center; overflow: hidden; touch-action: none; padding: 54px 0 64px; }
.viewer-stage img { max-width: 100%; max-height: 100%; object-fit: contain; transform-origin: center center; transition: transform .05s linear; user-select: none; -webkit-user-drag: none; }
.viewer-stage video { max-width: 100%; max-height: 100%; background: #000; }
.audio-view { display: flex; flex-direction: column; align-items: center; gap: 18px; padding: 24px; width: min(88vw, 360px); }
.audio-art { width: 120px; height: 120px; border-radius: 32px; display: flex; align-items: center; justify-content: center; background: radial-gradient(circle at 30% 25%, rgba(167,139,250,.4), rgba(11,17,26,.95) 70%); border: 1px solid rgba(255,255,255,.12); color: #ddd6fe; }
.audio-art .ic { width: 48px; height: 48px; }
.audio-name { text-align: center; font-size: 14px; line-height: 1.45; word-break: break-word; }
.audio-view audio { width: 100%; }
.viewer-caption { position: absolute; left: 0; right: 0; bottom: 0; padding: 14px 18px calc(16px + env(safe-area-inset-bottom)); background: linear-gradient(0deg, rgba(0,0,0,.8), transparent); color: #e2e8f0; font-size: 12.5px; text-align: center; word-break: break-word; pointer-events: none; }
.login-wrap { min-height: 100vh; display: flex; align-items: center; justify-content: center; padding: 24px; background: radial-gradient(80% 70% at 50% 20%, rgba(0,92,158,.45), rgba(5,7,12,0) 70%), var(--bg); }
.login-card { width: min(92vw, 380px); padding: 28px 24px 24px; border: 1px solid rgba(255,255,255,.1); border-radius: 26px; background: linear-gradient(160deg, rgba(255,255,255,.06), rgba(255,255,255,.02)); box-shadow: 0 24px 80px rgba(0,0,0,.45); }
.login-logo { width: 64px; height: 64px; display: flex; align-items: center; justify-content: center; border-radius: 20px; background: rgba(53,208,90,.08); border: 1px solid rgba(53,208,90,.2); margin-bottom: 18px; }
.login-title { margin: 0; font-family: Arimo, Inter, sans-serif; font-size: 30px; font-weight: 600; letter-spacing: -.03em; }
.login-sub { margin: 8px 0 24px; color: var(--muted); font-size: 14px; line-height: 1.55; }
.login-label { display: block; margin-bottom: 7px; color: #e2e8f0; font-size: 12.5px; font-weight: 600; }
.login-input { width: 100%; height: 50px; padding: 0 14px; border-radius: 14px; border: 1px solid rgba(255,255,255,.14); background: #070b12; color: #fff; outline: none; font-size: 16px; }
.login-input:focus { border-color: rgba(56,189,248,.6); box-shadow: 0 0 0 3px rgba(56,189,248,.12); }
.login-error { min-height: 20px; margin: 8px 0 4px; color: #fca5a5; font-size: 12.5px; }
.login-btn { width: 100%; height: 50px; border: 0; border-radius: 999px; background: var(--sky); color: #04121f; font-size: 15px; font-weight: 700; }
.login-btn:disabled { opacity: .6; }
.login-foot { margin: 16px 0 0; color: #64748b; font-size: 11.5px; text-align: center; line-height: 1.5; }
'@

$AppJs = @'
(function () {
  'use strict';
  var PL = window.PL || { page: 'folder', currentPath: '', search: '' };
  var currentPath = PL.currentPath || '';
  var selecting = false;
  var selected = new Set();
  var ICON = {
    download: '<svg class="ic" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"><path d="M12 4v12"/><path d="M7 11l5 5 5-5"/><path d="M4 20h16"/></svg>',
    edit: '<svg class="ic" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"><path d="M12 20h9"/><path d="M16.5 3.5a2.1 2.1 0 0 1 3 3L7 19l-4 1 1-4Z"/></svg>',
    trash: '<svg class="ic" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"><path d="M3 6h18"/><path d="M8 6V4h8v2"/><path d="M19 6l-1 14H6L5 6"/><path d="M10 11v6M14 11v6"/></svg>',
    select: '<svg class="ic" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"><rect x="4" y="4" width="16" height="16" rx="3"/><path d="M8 12l3 3 5-6"/></svg>',
    audio: '<svg class="ic" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"><path d="M9 18V5l11-2v13"/><circle cx="6" cy="18" r="3"/><circle cx="17" cy="16" r="3"/></svg>'
  };

  function $(sel, root) { return (root || document).querySelector(sel); }
  function $$(sel, root) { return Array.prototype.slice.call((root || document).querySelectorAll(sel)); }
  function esc(s) { return String(s).replace(/[&<>"']/g, function (c) { return ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' })[c]; }); }

  var toastEl = $('#toast');
  var toastTimer = null;
  function toast(msg, isError) {
    if (!toastEl) return;
    toastEl.textContent = msg;
    toastEl.className = 'toast show' + (isError ? ' error' : '');
    clearTimeout(toastTimer);
    toastTimer = setTimeout(function () { toastEl.className = 'toast'; }, 3200);
  }

  function request(url, options) {
    return fetch(url, options).then(function (r) {
      return r.json().catch(function () { return {}; }).then(function (j) {
        if (!r.ok || (j && j.ok === false)) throw new Error((j && j.error) || 'Request failed');
        return j;
      });
    });
  }

  var logoutBtn = $('#logoutBtn');
  if (logoutBtn) {
    logoutBtn.addEventListener('click', function () {
      fetch('/api/logout', { method: 'POST' }).then(function () { window.location.replace('/login'); }).catch(function () { window.location.replace('/login'); });
    });
  }
  var refreshBtn = $('#refreshBtn');
  if (refreshBtn) refreshBtn.addEventListener('click', function () { window.location.reload(); });

  var modalBackdrop = $('#modalBackdrop');
  var modalTitle = $('#modalTitle');
  var modalText = $('#modalText');
  var modalInput = $('#modalInput');
  var modalOk = $('#modalOk');
  var modalCancel = $('#modalCancel');
  var modalAction = null;

  function openModal(opts) {
    if (!modalBackdrop) return;
    modalTitle.textContent = opts.title || '';
    modalText.textContent = opts.text || '';
    modalText.style.display = opts.text ? 'block' : 'none';
    modalInput.style.display = opts.input ? 'block' : 'none';
    modalInput.value = opts.value || '';
    modalInput.placeholder = opts.placeholder || '';
    modalOk.textContent = opts.okText || 'OK';
    modalOk.className = 'btn ' + (opts.danger ? 'btn-danger' : 'btn-primary');
    modalCancel.textContent = opts.cancelText || 'Cancel';
    modalAction = opts.onOk || null;
    modalBackdrop.classList.add('open');
    modalBackdrop.setAttribute('aria-hidden', 'false');
    if (opts.input) {
      setTimeout(function () { modalInput.focus(); modalInput.select(); }, 60);
    }
  }
  function closeModal() {
    if (!modalBackdrop) return;
    modalBackdrop.classList.remove('open');
    modalBackdrop.setAttribute('aria-hidden', 'true');
    modalAction = null;
  }
  if (modalCancel) modalCancel.addEventListener('click', closeModal);
  if (modalBackdrop) modalBackdrop.addEventListener('click', function (e) { if (e.target === modalBackdrop) closeModal(); });
  if (modalOk) {
    modalOk.addEventListener('click', function () {
      var fn = modalAction;
      var value = modalInput ? modalInput.value : '';
      closeModal();
      if (fn) fn(value);
    });
  }
  if (modalInput) {
    modalInput.addEventListener('keydown', function (e) {
      if (e.key === 'Enter') { e.preventDefault(); if (modalOk) modalOk.click(); }
    });
  }

  var sheetBackdrop = $('#sheetBackdrop');
  var sheet = $('#sheet');
  function closeSheet() {
    if (!sheetBackdrop) return;
    sheetBackdrop.classList.remove('open');
    sheetBackdrop.setAttribute('aria-hidden', 'true');
    if (sheet) sheet.innerHTML = '';
  }
  function addSheetButton(label, icon, danger, onClick) {
    if (!sheet) return;
    var b = document.createElement('button');
    b.type = 'button';
    b.innerHTML = icon + '<span>' + esc(label) + '</span>';
    if (danger) b.className = 'danger';
    b.addEventListener('click', function () { closeSheet(); onClick(); });
    sheet.appendChild(b);
  }
  if (sheetBackdrop) sheetBackdrop.addEventListener('click', function (e) { if (e.target === sheetBackdrop) closeSheet(); });

  function triggerDownload(path) {
    var a = document.createElement('a');
    a.href = '/download?path=' + encodeURIComponent(path);
    a.setAttribute('download', '');
    document.body.appendChild(a);
    a.click();
    a.remove();
    toast('Download started');
  }

  function askRename(path, currentName) {
    openModal({
      title: 'Rename',
      text: 'Choose a new name for this item.',
      input: true,
      value: currentName,
      okText: 'Rename',
      onOk: function (newName) {
        newName = newName.trim();
        if (!newName || newName === currentName) return;
        request('/api/rename', {
          method: 'POST',
          headers: { 'Content-Type': 'application/json' },
          body: JSON.stringify({ path: path, newName: newName })
        }).then(function () {
          toast('Renamed');
          setTimeout(function () { window.location.reload(); }, 320);
        }).catch(function (err) { toast(err.message, true); });
      }
    });
  }

  function askMkdir() {
    openModal({
      title: 'New folder',
      text: 'Create a folder in ' + currentPath,
      input: true,
      placeholder: 'Folder name',
      okText: 'Create',
      onOk: function (name) {
        name = name.trim();
        if (!name) return;
        request('/api/mkdir', {
          method: 'POST',
          headers: { 'Content-Type': 'application/json' },
          body: JSON.stringify({ path: currentPath, name: name })
        }).then(function () {
          toast('Folder created');
          setTimeout(function () { window.location.reload(); }, 320);
        }).catch(function (err) { toast(err.message, true); });
      }
    });
  }

  function askDelete(paths, label) {
    var text = paths.length === 1
      ? 'Move "' + label + '" to the Recycle Bin?'
      : 'Move ' + paths.length + ' items to the Recycle Bin?';
    openModal({
      title: 'Delete',
      text: text,
      okText: 'Delete',
      danger: true,
      onOk: function () {
        request('/api/delete', {
          method: 'POST',
          headers: { 'Content-Type': 'application/json' },
          body: JSON.stringify({ paths: paths })
        }).then(function () {
          toast('Moved to Recycle Bin');
          setTimeout(function () { window.location.reload(); }, 380);
        }).catch(function (err) { toast(err.message, true); });
      }
    });
  }

  function openSheet(card) {
    if (!sheet || !sheetBackdrop) return;
    var path = card.dataset.path;
    var name = card.dataset.name;
    var isFolder = card.dataset.folder === 'true';
    sheet.innerHTML = '';
    var title = document.createElement('div');
    title.className = 'sheet-title';
    title.textContent = name;
    sheet.appendChild(title);
    if (!isFolder) addSheetButton('Download', ICON.download, false, function () { triggerDownload(path); });
    addSheetButton('Rename', ICON.edit, false, function () { askRename(path, name); });
    addSheetButton('Delete', ICON.trash, true, function () { askDelete([path], name); });
    addSheetButton(selected.has(path) ? 'Unselect' : 'Select', ICON.select, false, function () {
      var c = $$('.card').filter(function (el) { return el.dataset.path === path; })[0];
      if (c) toggleSelect(c);
    });
    sheetBackdrop.classList.add('open');
    sheetBackdrop.setAttribute('aria-hidden', 'false');
  }

  var gallery = $('#gallery');
  var bottomBar = $('#bottomBar');
  var selectCount = $('#selectCount');
  var selectBtn = $('#selectBtn');

  function updateSelection() {
    $$('.card', gallery).forEach(function (card) {
      card.classList.toggle('selected', selected.has(card.dataset.path));
    });
    if (gallery) gallery.classList.toggle('selecting', selecting || selected.size > 0);
    if (bottomBar) bottomBar.classList.toggle('show', selected.size > 0);
    if (selectCount) selectCount.textContent = selected.size + ' selected';
    if (selectBtn) selectBtn.classList.toggle('active', selecting);
  }

  function toggleSelect(card) {
    var path = card.dataset.path;
    if (selected.has(path)) selected.delete(path); else selected.add(path);
    if (selected.size === 0) selecting = false;
    updateSelection();
  }

  var pressTimer = null;
  var pressCard = null;
  var longPressed = false;
  var pressX = 0;
  var pressY = 0;

  function startPress(card, x, y) {
    pressCard = card;
    pressX = x;
    pressY = y;
    longPressed = false;
    clearTimeout(pressTimer);
    pressTimer = setTimeout(function () {
      if (!pressCard) return;
      longPressed = true;
      selecting = true;
      selected.add(pressCard.dataset.path);
      updateSelection();
      if (navigator.vibrate) navigator.vibrate(12);
    }, 480);
  }
  function cancelPress() {
    clearTimeout(pressTimer);
    pressTimer = null;
    pressCard = null;
  }

  function openCard(card) {
    var folder = card.dataset.folder === 'true';
    var path = card.dataset.path;
    if (folder) {
      window.location.href = '/?path=' + encodeURIComponent(path);
      return;
    }
    var kind = card.dataset.kind;
    if (kind === 'image' || kind === 'video' || kind === 'audio') {
      openViewer(card);
      return;
    }
    triggerDownload(path);
  }

  if (gallery) {
    gallery.addEventListener('pointerdown', function (e) {
      var card = e.target.closest('.card');
      if (!card || e.target.closest('.card-menu')) return;
      startPress(card, e.clientX, e.clientY);
    });
    gallery.addEventListener('pointermove', function (e) {
      if (pressTimer && (Math.abs(e.clientX - pressX) > 10 || Math.abs(e.clientY - pressY) > 10)) cancelPress();
    });
    gallery.addEventListener('pointerup', cancelPress);
    gallery.addEventListener('pointercancel', cancelPress);
    gallery.addEventListener('click', function (e) {
      var menuBtn = e.target.closest('[data-action="menu"]');
      if (menuBtn) {
        e.stopPropagation();
        var menuCard = menuBtn.closest('.card');
        if (menuCard) openSheet(menuCard);
        return;
      }
      var card = e.target.closest('.card');
      if (!card) return;
      if (longPressed) { longPressed = false; return; }
      if (selecting) { toggleSelect(card); return; }
      openCard(card);
    });
    gallery.addEventListener('keydown', function (e) {
      if (e.key !== 'Enter' && e.key !== ' ') return;
      var card = e.target.closest('.card');
      if (!card) return;
      e.preventDefault();
      if (selecting) toggleSelect(card); else openCard(card);
    });
  }

  if (selectBtn) {
    selectBtn.addEventListener('click', function () {
      if (selecting || selected.size > 0) {
        selecting = false;
        selected.clear();
      } else {
        selecting = true;
      }
      updateSelection();
    });
  }
  var cancelSelect = $('#cancelSelect');
  if (cancelSelect) cancelSelect.addEventListener('click', function () { selecting = false; selected.clear(); updateSelection(); });
  var selectAll = $('#selectAll');
  if (selectAll) {
    selectAll.addEventListener('click', function () {
      $$('.card', gallery).forEach(function (card) { if (card.style.display !== 'none') selected.add(card.dataset.path); });
      selecting = true;
      updateSelection();
    });
  }
  var deleteSelected = $('#deleteSelected');
  if (deleteSelected) {
    deleteSelected.addEventListener('click', function () {
      var paths = Array.from(selected);
      if (!paths.length) return;
      askDelete(paths, '');
    });
  }

  var uploadBtn = $('#uploadBtn');
  var filePicker = $('#filePicker');
  var newFolderBtn = $('#newFolderBtn');
  if (newFolderBtn) newFolderBtn.addEventListener('click', askMkdir);
  if (uploadBtn && filePicker) {
    uploadBtn.addEventListener('click', function () { filePicker.value = ''; filePicker.click(); });
  }
  if (filePicker) {
    filePicker.addEventListener('change', function () {
      var files = Array.prototype.slice.call(filePicker.files || []);
      if (files.length) uploadFiles(files);
    });
  }

  function uploadFiles(files) {
    var tray = $('#transferTray');
    if (!tray) return;
    var completed = 0;
    var failed = 0;
    files.forEach(function (file) {
      uploadOne(file, tray, function (ok) {
        completed++;
        if (!ok) failed++;
        if (completed === files.length) {
          setTimeout(function () {
            if (failed === 0) window.location.reload();
            else tray.classList.remove('show');
          }, 900);
        }
      });
    });
  }

  function uploadOne(file, tray, done) {
    var item = document.createElement('div');
    item.className = 'transfer-item';
    item.innerHTML = '<div class="transfer-row"><span>' + esc(file.name) + '</span><span class="transfer-pct">0%</span></div><div class="transfer-bar"><i style="width:0%"></i></div>';
    tray.appendChild(item);
    tray.classList.add('show');
    var xhr = new XMLHttpRequest();
    xhr.open('POST', '/api/upload?path=' + encodeURIComponent(currentPath) + '&name=' + encodeURIComponent(file.name));
    xhr.setRequestHeader('Content-Type', file.type || 'application/octet-stream');
    xhr.upload.onprogress = function (e) {
      if (!e.lengthComputable) return;
      var pct = Math.round((e.loaded / e.total) * 100);
      var pctEl = item.querySelector('.transfer-pct');
      var barEl = item.querySelector('.transfer-bar i');
      if (pctEl) pctEl.textContent = pct + '%';
      if (barEl) barEl.style.width = pct + '%';
    };
    xhr.onload = function () {
      var ok = xhr.status >= 200 && xhr.status < 300;
      item.classList.toggle('done', ok);
      item.classList.toggle('error', !ok);
      var pctEl = item.querySelector('.transfer-pct');
      var barEl = item.querySelector('.transfer-bar i');
      if (pctEl) pctEl.textContent = ok ? 'Done' : 'Failed';
      if (barEl && ok) barEl.style.width = '100%';
      if (!ok) {
        try {
          var j = JSON.parse(xhr.responseText);
          toast(j.error || 'Upload failed', true);
        } catch (e) { toast('Upload failed', true); }
      }
      done(ok);
    };
    xhr.onerror = function () {
      item.classList.add('error');
      var pctEl = item.querySelector('.transfer-pct');
      if (pctEl) pctEl.textContent = 'Failed';
      toast('Upload failed', true);
      done(false);
    };
    xhr.send(file);
  }

  var hiddenBtn = $('#hiddenBtn');
  var showHidden = localStorage.getItem('plShowHidden') !== '0';
  function applyHidden() {
    $$('.card').forEach(function (card) {
      if (card.dataset.hidden === 'true' && !showHidden) card.style.display = 'none';
      else card.style.display = '';
    });
    if (hiddenBtn) {
      hiddenBtn.classList.toggle('active', showHidden);
      hiddenBtn.setAttribute('aria-pressed', showHidden ? 'true' : 'false');
    }
  }
  if (hiddenBtn) {
    hiddenBtn.addEventListener('click', function () {
      showHidden = !showHidden;
      localStorage.setItem('plShowHidden', showHidden ? '1' : '0');
      applyHidden();
    });
  }
  applyHidden();

  var view = localStorage.getItem('plView') || 'grid';
  function applyView() {
    if (!gallery) return;
    gallery.classList.toggle('list', view === 'list');
    $$('.view-btn').forEach(function (b) { b.classList.toggle('active', b.dataset.view === view); });
  }
  $$('.view-btn').forEach(function (b) {
    b.addEventListener('click', function () {
      view = b.dataset.view;
      localStorage.setItem('plView', view);
      applyView();
    });
  });
  applyView();

  var sortSelect = $('#sortSelect');
  function applySort() {
    if (!gallery || !sortSelect) return;
    var mode = sortSelect.value;
    var cards = $$('.card', gallery);
    cards.sort(function (a, b) {
      var af = a.dataset.folder === 'true';
      var bf = b.dataset.folder === 'true';
      if (af !== bf) return af ? -1 : 1;
      var an = a.dataset.name.toLowerCase();
      var bn = b.dataset.name.toLowerCase();
      if (mode === 'name_desc') return bn.localeCompare(an);
      if (mode === 'newest') return Number(b.dataset.modified) - Number(a.dataset.modified);
      if (mode === 'oldest') return Number(a.dataset.modified) - Number(b.dataset.modified);
      if (mode === 'largest') return Number(b.dataset.size) - Number(a.dataset.size);
      if (mode === 'smallest') return Number(a.dataset.size) - Number(b.dataset.size);
      if (mode === 'type') {
        var ak = a.dataset.kind + an;
        var bk = b.dataset.kind + bn;
        return ak.localeCompare(bk);
      }
      return an.localeCompare(bn);
    });
    cards.forEach(function (c) { gallery.appendChild(c); });
  }
  if (sortSelect) {
    sortSelect.addEventListener('change', applySort);
    applySort();
  }

  var videoCanvases = $$('.vid-preview');
  if (videoCanvases.length) {
    var queue = [];
    var busy = false;
    var captureVideo = function (canvas, done) {
      var video = document.createElement('video');
      video.muted = true;
      video.playsInline = true;
      video.preload = 'metadata';
      video.src = canvas.dataset.src;
      var finished = false;
      var timer = setTimeout(finish, 9000);
      function finish() {
        if (finished) return;
        finished = true;
        clearTimeout(timer);
        video.removeAttribute('src');
        try { video.load(); } catch (e) {}
        done();
      }
      video.addEventListener('loadedmetadata', function () {
        var t = Math.min(0.4, Math.max(0.05, (video.duration || 1) * 0.1));
        try { video.currentTime = t; } catch (e) { finish(); }
      });
      video.addEventListener('seeked', function () {
        try {
          var w = canvas.width = 360;
          var h = canvas.height = Math.round(w * (video.videoHeight || 9) / (video.videoWidth || 16));
          canvas.getContext('2d').drawImage(video, 0, 0, w, h);
        } catch (e) {}
        finish();
      });
      video.addEventListener('error', finish);
    };
    var processQueue = function () {
      if (busy || !queue.length) return;
      busy = true;
      var canvas = queue.shift();
      captureVideo(canvas, function () { busy = false; processQueue(); });
    };
    if ('IntersectionObserver' in window) {
      var io = new IntersectionObserver(function (entries) {
        entries.forEach(function (entry) {
          if (entry.isIntersecting) {
            io.unobserve(entry.target);
            queue.push(entry.target);
            processQueue();
          }
        });
      }, { rootMargin: '220px' });
      videoCanvases.forEach(function (c) { io.observe(c); });
    } else {
      queue = videoCanvases.slice();
      processQueue();
    }
  }

  var viewer = $('#viewer');
  var viewerStage = $('#viewerStage');
  var viewerCaption = $('#viewerCaption');
  var viewerCounter = $('#viewerCounter');
  var viewerClose = $('#viewerClose');
  var viewerItems = [];
  var viewerIndex = 0;
  var viewerOpen = false;
  var scale = 1;
  var tx = 0;
  var ty = 0;
  var startDist = 0;
  var startScale = 1;
  var startX = 0;
  var startY = 0;
  var startTx = 0;
  var startTy = 0;
  var swipeStartX = 0;
  var swipeStartY = 0;
  var swipeStartTime = 0;
  var lastTap = 0;

  function applyTransform() {
    if (!viewerStage) return;
    var img = viewerStage.querySelector('img');
    if (img) img.style.transform = 'translate(' + tx + 'px,' + ty + 'px) scale(' + scale + ')';
  }
  function resetTransform() {
    scale = 1; tx = 0; ty = 0;
    applyTransform();
  }
  function collectMedia() {
    viewerItems = $$('.card').filter(function (c) {
      return c.style.display !== 'none' && ['image', 'video', 'audio'].indexOf(c.dataset.kind) >= 0;
    }).map(function (c) {
      return { path: c.dataset.path, name: c.dataset.name, kind: c.dataset.kind };
    });
  }
  function openViewer(card) {
    if (!viewer || !viewerStage) return;
    collectMedia();
    var idx = -1;
    for (var i = 0; i < viewerItems.length; i++) {
      if (viewerItems[i].path === card.dataset.path) { idx = i; break; }
    }
    if (idx < 0) return;
    viewerIndex = idx;
    viewerOpen = true;
    viewer.classList.add('open');
    viewer.setAttribute('aria-hidden', 'false');
    document.body.classList.add('viewer-open');
    if (!(history.state && history.state.plViewer)) {
      history.pushState({ plViewer: true }, '');
    }
    renderViewer();
  }
  function closeViewerUi() {
    if (!viewer) return;
    viewerOpen = false;
    viewer.classList.remove('open');
    viewer.setAttribute('aria-hidden', 'true');
    document.body.classList.remove('viewer-open');
    if (viewerStage) viewerStage.innerHTML = '';
    resetTransform();
  }
  function closeViewer() {
    if (history.state && history.state.plViewer) history.back();
    else closeViewerUi();
  }
  function renderViewer() {
    if (!viewerStage) return;
    var item = viewerItems[viewerIndex];
    if (!item) return;
    resetTransform();
    viewerStage.innerHTML = '';
    var url = '/stream?path=' + encodeURIComponent(item.path);
    if (item.kind === 'image') {
      var img = document.createElement('img');
      img.src = url;
      img.alt = item.name;
      img.draggable = false;
      viewerStage.appendChild(img);
    } else if (item.kind === 'video') {
      var v = document.createElement('video');
      v.src = url;
      v.controls = true;
      v.playsInline = true;
      v.preload = 'metadata';
      v.setAttribute('controlsList', 'nodownload');
      viewerStage.appendChild(v);
    } else {
      var wrap = document.createElement('div');
      wrap.className = 'audio-view';
      wrap.innerHTML = '<div class="audio-art">' + ICON.audio + '</div><div class="audio-name">' + esc(item.name) + '</div>';
      var a = document.createElement('audio');
      a.src = url;
      a.controls = true;
      a.autoplay = true;
      wrap.appendChild(a);
      viewerStage.appendChild(wrap);
    }
    if (viewerCaption) viewerCaption.textContent = item.name;
    if (viewerCounter) viewerCounter.textContent = (viewerIndex + 1) + ' / ' + viewerItems.length;
    [viewerIndex - 1, viewerIndex + 1].forEach(function (i) {
      if (i >= 0 && i < viewerItems.length && viewerItems[i].kind === 'image') {
        var pre = new Image();
        pre.src = '/stream?path=' + encodeURIComponent(viewerItems[i].path);
      }
    });
  }
  function distance(t1, t2) {
    var dx = t1.clientX - t2.clientX;
    var dy = t1.clientY - t2.clientY;
    return Math.sqrt(dx * dx + dy * dy);
  }

  if (viewerClose) viewerClose.addEventListener('click', closeViewer);
  window.addEventListener('popstate', function () { if (viewerOpen) closeViewerUi(); });
  document.addEventListener('keydown', function (e) {
    if (e.key === 'Escape') {
      closeModal();
      closeSheet();
      if (viewerOpen) closeViewer();
    }
    if (!viewerOpen) return;
    if (e.key === 'ArrowRight' && viewerIndex < viewerItems.length - 1) { viewerIndex++; renderViewer(); }
    if (e.key === 'ArrowLeft' && viewerIndex > 0) { viewerIndex--; renderViewer(); }
  });

  if (viewerStage) {
    viewerStage.addEventListener('touchstart', function (e) {
      var item = viewerItems[viewerIndex];
      if (!item) return;
      if (e.touches.length === 2 && item.kind === 'image') {
        startDist = distance(e.touches[0], e.touches[1]);
        startScale = scale;
      } else if (e.touches.length === 1) {
        startX = e.touches[0].clientX;
        startY = e.touches[0].clientY;
        startTx = tx;
        startTy = ty;
        swipeStartX = startX;
        swipeStartY = startY;
        swipeStartTime = Date.now();
        var now = Date.now();
        if (now - lastTap < 300) {
          lastTap = 0;
          if (scale > 1.05) { scale = 1; tx = 0; ty = 0; } else { scale = 2.4; }
          applyTransform();
        } else {
          lastTap = now;
        }
      }
    }, { passive: true });

    viewerStage.addEventListener('touchmove', function (e) {
      var item = viewerItems[viewerIndex];
      if (!item || item.kind !== 'image') return;
      if (e.touches.length === 2) {
        e.preventDefault();
        var d = distance(e.touches[0], e.touches[1]);
        if (startDist > 0) {
          scale = Math.min(5, Math.max(1, startScale * (d / startDist)));
          if (scale <= 1.02) { tx = 0; ty = 0; }
          applyTransform();
        }
      } else if (e.touches.length === 1 && scale > 1.02) {
        e.preventDefault();
        tx = startTx + (e.touches[0].clientX - startX);
        ty = startTy + (e.touches[0].clientY - startY);
        applyTransform();
      }
    }, { passive: false });

    viewerStage.addEventListener('touchend', function (e) {
      var item = viewerItems[viewerIndex];
      if (!item) return;
      if (e.touches.length === 0 && e.changedTouches.length === 1 && item.kind === 'image') {
        var t = e.changedTouches[0];
        var dx = t.clientX - swipeStartX;
        var dy = t.clientY - swipeStartY;
        var dt = Date.now() - swipeStartTime;
        if (scale <= 1.02 && Math.abs(dx) > 60 && Math.abs(dy) < 60 && dt < 600) {
          if (dx < 0 && viewerIndex < viewerItems.length - 1) { viewerIndex++; renderViewer(); }
          else if (dx > 0 && viewerIndex > 0) { viewerIndex--; renderViewer(); }
        }
      }
    }, { passive: true });
  }
})();
'@

function Get-IconSvg([string]$name) {
    switch ($name) {
        'logout' { return '<svg class="ic" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"><path d="M9 21H5a2 2 0 0 1-2-2V5a2 2 0 0 1 2-2h4"/><path d="M16 17l5-5-5-5"/><path d="M21 12H9"/></svg>' }
        'chevron' { return '<svg class="ic" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"><path d="M9 18l6-6-6-6"/></svg>' }
        'search' { return '<svg class="ic" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round"><circle cx="11" cy="11" r="7"/><path d="M20 20l-3.5-3.5"/></svg>' }
        'refresh' { return '<svg class="ic" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"><path d="M21 12a9 9 0 1 1-2.6-6.4"/><path d="M21 3v6h-6"/></svg>' }
        'back' { return '<svg class="ic" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"><path d="M15 18l-6-6 6-6"/></svg>' }
        'grid' { return '<svg class="ic" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linejoin="round"><rect x="3" y="3" width="7" height="7" rx="1.5"/><rect x="14" y="3" width="7" height="7" rx="1.5"/><rect x="3" y="14" width="7" height="7" rx="1.5"/><rect x="14" y="14" width="7" height="7" rx="1.5"/></svg>' }
        'list' { return '<svg class="ic" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round"><path d="M8 6h13M8 12h13M8 18h13"/><circle cx="3.5" cy="6" r="1" fill="currentColor"/><circle cx="3.5" cy="12" r="1" fill="currentColor"/><circle cx="3.5" cy="18" r="1" fill="currentColor"/></svg>' }
        'upload' { return '<svg class="ic" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"><path d="M12 16V4"/><path d="M7 9l5-5 5 5"/><path d="M4 20h16"/></svg>' }
        'plus' { return '<svg class="ic" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round"><path d="M12 5v14M5 12h14"/></svg>' }
        'dots' { return '<svg class="ic" viewBox="0 0 24 24" fill="currentColor"><circle cx="5" cy="12" r="1.7"/><circle cx="12" cy="12" r="1.7"/><circle cx="19" cy="12" r="1.7"/></svg>' }
        'download' { return '<svg class="ic" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"><path d="M12 4v12"/><path d="M7 11l5 5 5-5"/><path d="M4 20h16"/></svg>' }
        'edit' { return '<svg class="ic" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"><path d="M12 20h9"/><path d="M16.5 3.5a2.1 2.1 0 0 1 3 3L7 19l-4 1 1-4Z"/></svg>' }
        'trash' { return '<svg class="ic" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"><path d="M3 6h18"/><path d="M8 6V4h8v2"/><path d="M19 6l-1 14H6L5 6"/><path d="M10 11v6M14 11v6"/></svg>' }
        'close' { return '<svg class="ic" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round"><path d="M6 6l12 12M18 6L6 18"/></svg>' }
        'play' { return '<svg class="ic" viewBox="0 0 24 24" fill="currentColor"><path d="M8 5v14l11-7Z"/></svg>' }
        'check' { return '<svg class="ic" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.4" stroke-linecap="round" stroke-linejoin="round"><path d="M5 12l4 4L19 6"/></svg>' }
        'eye' { return '<svg class="ic" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"><path d="M2 12s3.5-7 10-7 10 7 10 7-3.5 7-10 7-10-7-10-7Z"/><circle cx="12" cy="12" r="3"/></svg>' }
        'select' { return '<svg class="ic" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"><rect x="4" y="4" width="16" height="16" rx="3"/><path d="M8 12l3 3 5-6"/></svg>' }
        'folder' { return '<svg class="ic" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"><path d="M3 7a2 2 0 0 1 2-2h4l2 2h8a2 2 0 0 1 2 2v8a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2Z"/></svg>' }
        default { return '<svg class="ic" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8"><circle cx="12" cy="12" r="9"/></svg>' }
    }
}

function Get-LogoSvg([int]$size = 28) {
    $s = [string]$size
    return '<svg width="' + $s + '" height="' + $s + '" viewBox="0 0 64 64" aria-hidden="true"><path fill="#35D05A" d="M32 4C18 4 9 15 9 28c0 12 8 23 23 32 15-9 23-20 23-32C55 15 46 4 32 4Z"/><ellipse cx="22" cy="27" rx="7" ry="9" fill="#0B1A12" transform="rotate(-18 22 27)"/><ellipse cx="42" cy="27" rx="7" ry="9" fill="#0B1A12" transform="rotate(18 42 27)"/><path d="M23 43c5 5 13 5 18 0" fill="none" stroke="#0B1A12" stroke-width="4" stroke-linecap="round"/></svg>'
}

$Sessions = New-Object 'System.Collections.Concurrent.ConcurrentDictionary[string,datetime]'
$Config = @{
    Root = $ScriptRoot
    PasswordFile = $PasswordFile
    ThumbCache = $ThumbCache
    Sessions = $Sessions
    Port = $Port
    BaseCss = $BaseCss
    AppJs = $AppJs
}

$HandlerScript = {
    param($ctx, $cfg)

    $req = $ctx.Request
    $res = $ctx.Response
    $sessions = $cfg.Sessions
    $BaseCss = $cfg.BaseCss
    $AppJs = $cfg.AppJs

    function HtmlEncode([string]$s) {
        if ($null -eq $s) { return '' }
        return [System.Net.WebUtility]::HtmlEncode($s)
    }
    function UrlEnc([string]$s) {
        if ($null -eq $s) { return '' }
        return [System.Uri]::EscapeDataString($s)
    }
    function Send-Bytes($c, [int]$status, [string]$contentType, [byte[]]$bytes) {
        $r = $c.Response
        $r.StatusCode = $status
        $r.ContentType = $contentType
        $r.ContentLength64 = $bytes.Length
        $r.OutputStream.Write($bytes, 0, $bytes.Length)
    }
    function Send-Text($c, [int]$status, [string]$contentType, [string]$text) {
        $bytes = [System.Text.Encoding]::UTF8.GetBytes($text)
        Send-Bytes $c $status $contentType $bytes
    }
    function Send-Json($c, [int]$status, $obj) {
        $json = $obj | ConvertTo-Json -Depth 6 -Compress
        Send-Text $c $status 'application/json; charset=utf-8' $json
    }
    function Send-Html($c, [int]$status, [string]$html) {
        $c.Response.Headers['Cache-Control'] = 'no-store'
        Send-Text $c $status 'text/html; charset=utf-8' $html
    }
    function Redirect($c, [string]$location) {
        $c.Response.StatusCode = 302
        $c.Response.RedirectLocation = $location
        $c.Response.Headers['Cache-Control'] = 'no-store'
        $c.Response.ContentLength64 = 0
    }
    function Get-JsonBody($c) {
        $reader = New-Object System.IO.StreamReader($c.Request.InputStream, [System.Text.Encoding]::UTF8)
        try { $raw = $reader.ReadToEnd() } finally { $reader.Dispose() }
        if ([string]::IsNullOrWhiteSpace($raw)) { return @{} }
        return ($raw | ConvertFrom-Json)
    }
    function Get-SessionToken($c) {
        $cookie = $c.Request.Cookies['pl_session']
        if ($null -eq $cookie) { return $null }
        return $cookie.Value
    }
    function Test-Auth($c) {
        $token = Get-SessionToken $c
        if ([string]::IsNullOrEmpty($token)) { return $false }
        if ($sessions.ContainsKey($token)) {
            $expiry = $sessions[$token]
            if ($expiry -gt [datetime]::UtcNow) { return $true }
        }
        return $false
    }
    function Set-SessionCookie($c, [string]$token, [int]$maxAge) {
        $c.Response.Headers.Add('Set-Cookie', "pl_session=$token; Path=/; HttpOnly; SameSite=Lax; Max-Age=$maxAge")
    }
    function Test-Password([string]$password) {
        if (-not (Test-Path -LiteralPath $cfg.PasswordFile)) { return $false }
        $line = (Get-Content -LiteralPath $cfg.PasswordFile -Raw).Trim()
        $parts = $line -split ':'
        if ($parts.Length -ne 3) { return $false }
        $iterations = [int]$parts[0]
        $salt = [Convert]::FromBase64String($parts[1])
        $expected = [Convert]::FromBase64String($parts[2])
        $kdf = New-Object Security.Cryptography.Rfc2898DeriveBytes($password, $salt, $iterations)
        try { $actual = $kdf.GetBytes($expected.Length) } finally { $kdf.Dispose() }
        if ($actual.Length -ne $expected.Length) { return $false }
        $diff = 0
        for ($i = 0; $i -lt $actual.Length; $i++) { $diff = $diff -bor ($actual[$i] -bxor $expected[$i]) }
        return ($diff -eq 0)
    }
    function New-SessionToken {
        $bytes = New-Object byte[] 32
        $rng = [Security.Cryptography.RandomNumberGenerator]::Create()
        $rng.GetBytes($bytes)
        $rng.Dispose()
        return ([BitConverter]::ToString($bytes)).Replace('-', '').ToLowerInvariant()
    }
    function Test-AllowedPath([string]$path) {
        if ([string]::IsNullOrWhiteSpace($path)) { return $false }
        if ($path -notmatch '^[A-Za-z]:\\') { return $false }
        if ($path -match '(^|[\\/])\.\.([\\/]|$)') { return $false }
        return $true
    }
    function Get-NormalizedPath([string]$path) {
        try {
            $full = [System.IO.Path]::GetFullPath($path)
            if ($full.Length -gt 3 -and $full.EndsWith('\')) { $full = $full.TrimEnd([char]'\') }
            return $full
        } catch {
            return $null
        }
    }
    function Test-ProtectedPath([string]$path) {
        $full = Get-NormalizedPath $path
        if ($null -eq $full) { return $true }
        $full = $full.TrimEnd([char]'\')
        if ($full -match '^[A-Za-z]:$') { return $true }
        $lower = $full.ToLowerInvariant()
        $blocked = @(':\windows', ':\program files', ':\program files (x86)', ':\programdata')
        foreach ($b in $blocked) {
            $pattern = '^[a-z]' + [regex]::Escape($b) + '($|\\)'
            if ($lower -match $pattern) { return $true }
        }
        return $false
    }
    function Get-SafeName([string]$name) {
        if ([string]::IsNullOrWhiteSpace($name)) { return $null }
        $n = $name.Trim()
        if ($n -eq '.' -or $n -eq '..') { return $null }
        if ($n.IndexOfAny([System.IO.Path]::GetInvalidFileNameChars()) -ge 0) { return $null }
        if ($n.Contains('\') -or $n.Contains('/')) { return $null }
        if ($n.Length -gt 180) { return $null }
        return $n
    }
    function Get-UniquePath([string]$path) {
        if (-not (Test-Path -LiteralPath $path)) { return $path }
        $dir = Split-Path -Parent $path
        $base = [System.IO.Path]::GetFileNameWithoutExtension($path)
        $ext = [System.IO.Path]::GetExtension($path)
        for ($i = 1; $i -lt 1000; $i++) {
            $candidate = Join-Path $dir ($base + ' (' + $i + ')' + $ext)
            if (-not (Test-Path -LiteralPath $candidate)) { return $candidate }
        }
        return $path
    }
    function Get-Kind([string]$ext, [bool]$isFolder) {
        if ($isFolder) { return 'folder' }
        $e = $ext.ToLowerInvariant()
        if ($e -in @('.jpg','.jpeg','.png','.gif','.webp','.bmp','.jfif','.heic','.heif')) { return 'image' }
        if ($e -in @('.mp4','.m4v','.webm','.mov','.mkv','.avi','.3gp')) { return 'video' }
        if ($e -in @('.mp3','.wav','.m4a','.ogg','.oga','.flac','.aac','.wma')) { return 'audio' }
        if ($e -eq '.pdf') { return 'pdf' }
        if ($e -in @('.doc','.docx','.txt','.rtf','.odt','.xls','.xlsx','.csv','.ppt','.pptx','.md')) { return 'doc' }
        if ($e -in @('.zip','.rar','.7z','.tar','.gz','.apk','.exe','.msi')) { return 'archive' }
        return 'file'
    }
    function Get-KindLabel([string]$kind) {
        switch ($kind) {
            'folder' { return 'Folder' }
            'image' { return 'Photo' }
            'video' { return 'Video' }
            'audio' { return 'Audio' }
            'pdf' { return 'PDF' }
            'doc' { return 'Document' }
            'archive' { return 'Archive' }
            default { return 'File' }
        }
    }
    function Format-Size([long]$bytes) {
        if ($bytes -lt 1024) { return "$bytes B" }
        if ($bytes -lt 1048576) { return ('{0:0.#} KB' -f ($bytes / 1024)) }
        if ($bytes -lt 1073741824) { return ('{0:0.#} MB' -f ($bytes / 1048576)) }
        return ('{0:0.##} GB' -f ($bytes / 1073741824))
    }
    function Get-MimeType([string]$ext) {
        switch ($ext.ToLowerInvariant()) {
            '.jpg' { return 'image/jpeg' }
            '.jpeg' { return 'image/jpeg' }
            '.png' { return 'image/png' }
            '.gif' { return 'image/gif' }
            '.webp' { return 'image/webp' }
            '.bmp' { return 'image/bmp' }
            '.svg' { return 'image/svg+xml' }
            '.mp4' { return 'video/mp4' }
            '.m4v' { return 'video/mp4' }
            '.webm' { return 'video/webm' }
            '.mov' { return 'video/quicktime' }
            '.mkv' { return 'video/x-matroska' }
            '.avi' { return 'video/x-msvideo' }
            '.3gp' { return 'video/3gpp' }
            '.mp3' { return 'audio/mpeg' }
            '.wav' { return 'audio/wav' }
            '.m4a' { return 'audio/mp4' }
            '.ogg' { return 'audio/ogg' }
            '.oga' { return 'audio/ogg' }
            '.flac' { return 'audio/flac' }
            '.aac' { return 'audio/aac' }
            '.pdf' { return 'application/pdf' }
            '.zip' { return 'application/zip' }
            '.txt' { return 'text/plain; charset=utf-8' }
            '.md' { return 'text/plain; charset=utf-8' }
            '.csv' { return 'text/csv; charset=utf-8' }
            '.json' { return 'application/json; charset=utf-8' }
            '.html' { return 'text/html; charset=utf-8' }
            '.htm' { return 'text/html; charset=utf-8' }
            default { return 'application/octet-stream' }
        }
    }
    function Get-ItemInfo($entry, [string]$searchRoot) {
        $isFolder = $entry -is [System.IO.DirectoryInfo]
        $ext = ''
        if (-not $isFolder) { $ext = $entry.Extension }
        $kind = Get-Kind $ext $isFolder
        $hidden = (($entry.Attributes -band [System.IO.FileAttributes]::Hidden) -ne 0)
        $size = 0
        if (-not $isFolder) { $size = $entry.Length }
        $sizeText = ''
        if (-not $isFolder) { $sizeText = Format-Size $size }
        $extLabel = ''
        if (-not $isFolder) { $extLabel = $ext.TrimStart([char]'.').ToUpperInvariant() }
        if ([string]::IsNullOrEmpty($extLabel)) { $extLabel = 'FILE' }
        $hint = ''
        if (-not [string]::IsNullOrEmpty($searchRoot)) {
            $parent = ''
            if ($isFolder) {
                if ($null -ne $entry.Parent) { $parent = $entry.Parent.FullName }
            } else {
                $parent = $entry.DirectoryName
            }
            if (-not [string]::IsNullOrEmpty($parent)) {
                if ($parent -eq $searchRoot) { $hint = 'in: .' }
                else { $hint = 'in: ' + $parent.Substring($searchRoot.Length).TrimStart([char]'\') }
            }
        }
        return [pscustomobject]@{
            name = $entry.Name
            path = $entry.FullName
            isFolder = $isFolder
            isHidden = $hidden
            size = $size
            sizeText = $sizeText
            kind = $kind
            kindLabel = Get-KindLabel $kind
            ext = $extLabel
            modified = $entry.LastWriteTimeUtc.ToString('o')
            modifiedTicks = $entry.LastWriteTimeUtc.Ticks
            hint = $hint
        }
    }
    function Get-DirectoryItems([string]$folderPath) {
        $dir = New-Object System.IO.DirectoryInfo($folderPath)
        $list = New-Object System.Collections.ArrayList
        try { $entries = $dir.GetFileSystemInfos() } catch { return @() }
        foreach ($entry in $entries) {
            [void]$list.Add((Get-ItemInfo $entry ''))
        }
        $sorted = $list | Sort-Object @{ Expression = { -not $_.isFolder } }, @{ Expression = { $_.name.ToLowerInvariant() } }
        return @($sorted)
    }
    function Get-SearchItems([string]$root, [string]$query) {
        $results = New-Object System.Collections.ArrayList
        try {
            $found = Get-ChildItem -LiteralPath $root -Recurse -Force -ErrorAction SilentlyContinue |
                Where-Object { $_.Name -like "*$query*" } |
                Select-Object -First 300
            foreach ($entry in $found) {
                [void]$results.Add((Get-ItemInfo $entry $root))
            }
        } catch {}
        $sorted = $results | Sort-Object @{ Expression = { -not $_.isFolder } }, @{ Expression = { $_.name.ToLowerInvariant() } }
        return @($sorted)
    }
    function Get-DriveList {
        $drives = @()
        foreach ($d in [System.IO.DriveInfo]::GetDrives()) {
            try {
                if (-not $d.IsReady) { continue }
                if ($d.DriveType -ne [System.IO.DriveType]::Fixed -and $d.DriveType -ne [System.IO.DriveType]::Removable) { continue }
                $total = [double]$d.TotalSize
                $free = [double]$d.AvailableFreeSpace
                $pct = 0
                if ($total -gt 0) { $pct = [int](($total - $free) / $total * 100) }
                $label = 'Local Disk'
                if (-not [string]::IsNullOrWhiteSpace($d.VolumeLabel)) { $label = $d.VolumeLabel }
                $letter = $d.Name.Substring(0, 2)
                $freeGB = [Math]::Round($free / 1GB, 1)
                $totalGB = [Math]::Round($total / 1GB, 1)
                $drives += [pscustomobject]@{
                    name = $d.Name
                    root = $d.RootDirectory.FullName
                    letter = $letter
                    label = $label
                    freeGB = $freeGB
                    totalGB = $totalGB
                    pct = $pct
                }
            } catch {}
        }
        return @($drives | Sort-Object name)
    }
    function Get-Breadcrumbs([string]$path) {
        $full = Get-NormalizedPath $path
        $parts = @()
        if ($full -match '^([A-Za-z]:)\\?(.*)$') {
            $drive = $Matches[1]
            $rest = $Matches[2]
            $acc = $drive + '\'
            $parts += [pscustomobject]@{ name = $drive; path = $acc }
            if (-not [string]::IsNullOrEmpty($rest)) {
                foreach ($seg in ($rest -split '\\')) {
                    if ([string]::IsNullOrEmpty($seg)) { continue }
                    $acc = Join-Path $acc $seg
                    $parts += [pscustomobject]@{ name = $seg; path = $acc }
                }
            }
        }
        return @($parts)
    }
    function Get-ParentPath([string]$path) {
        $full = Get-NormalizedPath $path
        if ($full -match '^[A-Za-z]:\\?$') { return '' }
        $parent = Split-Path -Parent $full
        if ([string]::IsNullOrEmpty($parent)) { return '' }
        if ($parent -match '^[A-Za-z]:$') { return $parent + '\' }
        return $parent
    }
    function Get-DisplayName([string]$path) {
        $full = Get-NormalizedPath $path
        if ($full -match '^[A-Za-z]:\\?$') { return $full.Substring(0, 2) }
        $leaf = Split-Path -Leaf $full
        if ([string]::IsNullOrEmpty($leaf)) { return $full }
        return $leaf
    }
    function Get-PageHtml([string]$title, [string]$body, [string]$extraJs) {
        $html = @'
<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1, viewport-fit=cover">
<meta name="theme-color" content="#05070c">
<title>__TITLE__</title>
<style>
__BASE_CSS__
</style>
</head>
<body>
__BODY__
<div class="modal-backdrop" id="modalBackdrop" aria-hidden="true">
  <div class="modal" role="dialog" aria-modal="true" aria-labelledby="modalTitle">
    <h3 id="modalTitle"></h3>
    <p id="modalText"></p>
    <input id="modalInput" type="text" autocomplete="off">
    <div class="modal-actions">
      <button class="btn btn-ghost" id="modalCancel" type="button">Cancel</button>
      <button class="btn btn-primary" id="modalOk" type="button">OK</button>
    </div>
  </div>
</div>
<div class="modal-backdrop" id="sheetBackdrop" aria-hidden="true"><div class="sheet" id="sheet"></div></div>
<div class="toast" id="toast" role="status" aria-live="polite"></div>
<div class="transfer-tray" id="transferTray"></div>
<input type="file" id="filePicker" multiple style="display:none">
<div class="viewer" id="viewer" aria-hidden="true">
  <div class="viewer-top"><span class="viewer-counter" id="viewerCounter"></span><button class="viewer-close" id="viewerClose" type="button" aria-label="Close viewer"><svg class="ic" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round"><path d="M6 6l12 12M18 6L6 18"/></svg></button></div>
  <div class="viewer-stage" id="viewerStage"></div>
  <div class="viewer-caption" id="viewerCaption"></div>
</div>
<script>
__APP_JS__
__EXTRA_JS__
</script>
</body>
</html>
'@
        return $html.Replace('__TITLE__', (HtmlEncode $title)).Replace('__BASE_CSS__', $BaseCss).Replace('__BODY__', $body).Replace('__APP_JS__', $AppJs).Replace('__EXTRA_JS__', $extraJs)
    }
    function Get-LoginPage {
        $html = @'
<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1, viewport-fit=cover">
<meta name="theme-color" content="#05070c">
<title>Sign in - SUMAN's PC</title>
<style>
__BASE_CSS__
</style>
</head>
<body>
<div class="login-wrap">
  <form class="login-card" id="loginForm" autocomplete="on">
    <div class="login-logo">__LOGO__</div>
    <h1 class="login-title">SUMAN's PC</h1>
    <p class="login-sub">Enter your PC password to connect.</p>
    <label class="login-label" for="password">Password</label>
    <input class="login-input" id="password" name="password" type="password" autocomplete="current-password" autofocus required>
    <p class="login-error" id="loginError" role="alert"></p>
    <button class="login-btn" id="loginBtn" type="submit">Sign in</button>
    <p class="login-foot">Local Wi-Fi only. Your password stays on your PC.</p>
  </form>
</div>
<script>
(function () {
  var form = document.getElementById('loginForm');
  var input = document.getElementById('password');
  var btn = document.getElementById('loginBtn');
  var err = document.getElementById('loginError');
  form.addEventListener('submit', function (e) {
    e.preventDefault();
    err.textContent = '';
    btn.disabled = true;
    btn.textContent = 'Signing in...';
    fetch('/api/login', { method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify({ password: input.value }) })
      .then(function (r) { return r.json().then(function (j) { return { ok: r.ok, body: j }; }); })
      .then(function (res) {
        if (res.ok && res.body && res.body.ok) { window.location.replace('/'); return; }
        err.textContent = (res.body && res.body.error) ? res.body.error : 'Incorrect password.';
        btn.disabled = false;
        btn.textContent = 'Sign in';
        input.select();
      })
      .catch(function () {
        err.textContent = 'Could not reach the server. Try again.';
        btn.disabled = false;
        btn.textContent = 'Sign in';
      });
  });
})();
</script>
</body>
</html>
'@
        return $html.Replace('__BASE_CSS__', $BaseCss).Replace('__LOGO__', (Get-LogoSvg 44))
    }
    function Get-Topbar {
        return '<div class="topbar"><div class="brand">' + (Get-LogoSvg 28) + '<span>SUMAN''s PC</span></div><div class="top-actions"><button class="icon-btn" id="refreshBtn" type="button" title="Refresh" aria-label="Refresh">' + (Get-IconSvg 'refresh') + '</button><button class="icon-btn" id="logoutBtn" type="button" title="Log out" aria-label="Log out">' + (Get-IconSvg 'logout') + '</button></div></div>'
    }
    function Get-ErrorPage([string]$title, [string]$message) {
        $body = Get-Topbar + '<main class="home"><div class="empty"><div class="empty-icon">' + (Get-IconSvg 'folder') + '</div><h2>' + (HtmlEncode $title) + '</h2><p>' + (HtmlEncode $message) + '</p><a class="btn btn-primary" href="/">Back to drives</a></div></main>'
        return Get-PageHtml ($title + " - SUMAN's PC") $body "window.PL = { page: 'home', currentPath: '' };"
    }
    function Get-CardHtml($item, [bool]$searchMode) {
        $pathAttr = HtmlEncode $item.path
        $nameAttr = HtmlEncode $item.name
        $hiddenAttr = 'false'
        if ($item.isHidden) { $hiddenAttr = 'true' }
        $folderAttr = 'false'
        if ($item.isFolder) { $folderAttr = 'true' }
        $kind = $item.kind
        $thumb = ''
        if ($item.isFolder) {
            $thumb = '<div class="thumb folder-tile">' + (Get-IconSvg 'folder') + '</div>'
        } elseif ($kind -eq 'image') {
            $thumbUrl = '/thumb?path=' + (UrlEnc $item.path) + '&w=360'
            $thumb = '<div class="thumb"><span class="thumb-fallback">' + (HtmlEncode $item.ext) + '</span><img loading="lazy" decoding="async" src="' + $thumbUrl + '" alt="" onerror="this.style.display=''none''"></div>'
        } elseif ($kind -eq 'video') {
            $streamUrl = '/stream?path=' + (UrlEnc $item.path)
            $thumb = '<div class="thumb"><canvas class="vid-preview" data-src="' + $streamUrl + '"></canvas><span class="play-badge">' + (Get-IconSvg 'play') + '</span></div>'
        } elseif ($kind -eq 'audio') {
            $thumb = '<div class="thumb ext-tile kind-audio"><span class="ext-label">' + (HtmlEncode $item.ext) + '</span></div>'
        } else {
            $thumb = '<div class="thumb ext-tile kind-' + (HtmlEncode $kind) + '"><span class="ext-label">' + (HtmlEncode $item.ext) + '</span></div>'
        }
        $meta = HtmlEncode $item.kindLabel
        if (-not $item.isFolder -and -not [string]::IsNullOrEmpty($item.sizeText)) {
            $meta = $meta + ' &middot; ' + (HtmlEncode $item.sizeText)
        }
        if ($item.isHidden) { $meta = $meta + ' <span class="badge">Hidden</span>' }
        $hint = ''
        if ($searchMode -and -not [string]::IsNullOrEmpty($item.hint)) {
            $hint = '<div class="hint">' + (HtmlEncode $item.hint) + '</div>'
        }
        $html = '<article class="card" role="button" tabindex="0" data-path="' + $pathAttr + '" data-name="' + $nameAttr + '" data-folder="' + $folderAttr + '" data-kind="' + (HtmlEncode $kind) + '" data-hidden="' + $hiddenAttr + '" data-size="' + $item.size + '" data-modified="' + $item.modifiedTicks + '">'
        $html += $thumb
        $html += '<div class="card-body"><div class="file-name">' + $nameAttr + '</div><div class="file-meta">' + $meta + '</div>' + $hint + '</div>'
        $html += '<button class="card-menu" type="button" data-action="menu" aria-label="Actions for ' + $nameAttr + '">' + (Get-IconSvg 'dots') + '</button>'
        $html += '<span class="check" aria-hidden="true">' + (Get-IconSvg 'check') + '</span>'
        $html += '</article>'
        return $html
    }
    function Get-HomePage {
        $drives = @(Get-DriveList)
        $sb = New-Object System.Text.StringBuilder
        [void]$sb.Append((Get-Topbar))
        [void]$sb.Append('<main class="home">')
        [void]$sb.Append('<p class="eyebrow">Connected over local Wi-Fi</p>')
        [void]$sb.Append('<h1 class="home-title">Your PC</h1>')
        [void]$sb.Append('<p class="home-sub">Choose a drive to browse photos, videos, documents, music, apps, and ZIP files.</p>')
        if ($drives.Count -eq 0) {
            [void]$sb.Append('<div class="empty"><div class="empty-icon">' + (Get-IconSvg 'folder') + '</div><h2>No drives found</h2><p>Make sure at least one local drive is ready on your PC.</p></div>')
        } else {
            [void]$sb.Append('<div class="drive-grid">')
            foreach ($d in $drives) {
                $link = '/?path=' + (UrlEnc $d.root)
                [void]$sb.Append('<a class="drive-card" href="' + $link + '">')
                [void]$sb.Append('<div class="drive-icon">' + (HtmlEncode $d.letter) + '</div>')
                [void]$sb.Append('<div class="drive-info"><div class="drive-name">' + (HtmlEncode $d.label) + '</div><div class="drive-meta">' + (HtmlEncode $d.name) + ' &middot; ' + $d.freeGB + ' GB free of ' + $d.totalGB + ' GB</div><div class="bar"><i style="width:' + $d.pct + '%"></i></div></div>')
                [void]$sb.Append('<span class="drive-arrow">' + (Get-IconSvg 'chevron') + '</span></a>')
            }
            [void]$sb.Append('</div>')
        }
        [void]$sb.Append('<div class="tips"><strong>Quick tips</strong><ul><li>Tap a photo or video to open the full-screen viewer.</li><li>Long-press an item to select several, then delete them together.</li><li>Use the menu on a card for download, rename, or delete.</li><li>Write actions are blocked in Windows, Program Files, ProgramData, and drive roots.</li></ul></div>')
        [void]$sb.Append('</main>')
        return Get-PageHtml "Drives - SUMAN's PC" $sb.ToString() "window.PL = { page: 'home', currentPath: '' };"
    }
    function Get-FolderPage([string]$folderPath, [string]$query) {
        $full = Get-NormalizedPath $folderPath
        if ($null -eq $full -or -not (Test-Path -LiteralPath $full -PathType Container)) {
            return Get-ErrorPage 'Folder not found' 'That folder no longer exists on your PC.'
        }
        $q = ''
        if ($null -ne $query) { $q = $query.Trim() }
        $searchMode = $q.Length -gt 0
        if ($searchMode) { $items = @(Get-SearchItems $full $q) } else { $items = @(Get-DirectoryItems $full) }
        $crumbs = Get-Breadcrumbs $full
        $parent = Get-ParentPath $full
        $backLink = '/'
        if ($searchMode) { $backLink = '/?path=' + (UrlEnc $full) }
        elseif (-not [string]::IsNullOrEmpty($parent)) { $backLink = '/?path=' + (UrlEnc $parent) }

        $sb = New-Object System.Text.StringBuilder
        [void]$sb.Append((Get-Topbar))
        [void]$sb.Append('<div class="pathbar"><a class="back-btn" href="' + $backLink + '" aria-label="Back">' + (Get-IconSvg 'back') + '</a><div class="crumbs">')
        for ($i = 0; $i -lt $crumbs.Count; $i++) {
            $c = $crumbs[$i]
            $isLast = ($i -eq $crumbs.Count - 1)
            if ($i -gt 0) { [void]$sb.Append('<span class="crumb-sep">/</span>') }
            if ($isLast -and -not $searchMode) {
                [void]$sb.Append('<span class="crumb current">' + (HtmlEncode $c.name) + '</span>')
            } else {
                [void]$sb.Append('<a class="crumb" href="/?path=' + (UrlEnc $c.path) + '">' + (HtmlEncode $c.name) + '</a>')
            }
        }
        [void]$sb.Append('</div></div>')
        [void]$sb.Append('<main class="content">')
        [void]$sb.Append('<div class="toolbar">')
        [void]$sb.Append('<form class="search-form" method="get" action="/"><input type="hidden" name="path" value="' + (HtmlEncode $full) + '"><span class="search-ico">' + (Get-IconSvg 'search') + '</span><input class="search-input" type="search" name="q" value="' + (HtmlEncode $q) + '" placeholder="Search this folder and subfolders" autocomplete="off" enterkeyhint="search"></form>')
        [void]$sb.Append('<div class="tool-row">')
        [void]$sb.Append('<div class="seg"><button class="tool-btn view-btn" data-view="grid" type="button" title="Grid view" aria-label="Grid view">' + (Get-IconSvg 'grid') + '</button><button class="tool-btn view-btn" data-view="list" type="button" title="List view" aria-label="List view">' + (Get-IconSvg 'list') + '</button></div>')
        [void]$sb.Append('<select class="select" id="sortSelect" aria-label="Sort items"><option value="name_asc">Name A-Z</option><option value="name_desc">Name Z-A</option><option value="newest">Newest</option><option value="oldest">Oldest</option><option value="largest">Largest</option><option value="smallest">Smallest</option><option value="type">Type</option></select>')
        [void]$sb.Append('<button class="tool-btn" id="hiddenBtn" type="button" title="Show hidden files" aria-label="Show hidden files">' + (Get-IconSvg 'eye') + '</button>')
        [void]$sb.Append('<button class="tool-btn" id="selectBtn" type="button" title="Select items" aria-label="Select items">' + (Get-IconSvg 'select') + '</button>')
        if (-not $searchMode) {
            [void]$sb.Append('<button class="tool-btn primary" id="uploadBtn" type="button">' + (Get-IconSvg 'upload') + '<span>Upload</span></button>')
            [void]$sb.Append('<button class="tool-btn" id="newFolderBtn" type="button">' + (Get-IconSvg 'plus') + '<span>New folder</span></button>')
        }
        [void]$sb.Append('</div></div>')

        if ($searchMode) {
            $count = $items.Count
            $note = 'Searching in ' + $full
            if ($count -ge 300) { $note += ' - showing the first 300 matches' }
            $resultWord = 'results'
            if ($count -eq 1) { $resultWord = 'result' }
            [void]$sb.Append('<div class="results-head"><h1 class="results-title">' + $count + ' ' + $resultWord + ' for &ldquo;' + (HtmlEncode $q) + '&rdquo;</h1><p class="results-sub">' + (HtmlEncode $note) + '</p></div>')
        }

        if ($items.Count -eq 0) {
            if ($searchMode) {
                [void]$sb.Append('<div class="empty"><div class="empty-icon">' + (Get-IconSvg 'search') + '</div><h2>No matches</h2><p>Nothing in this folder tree matched &ldquo;' + (HtmlEncode $q) + '&rdquo;. Try a shorter name or a different folder.</p><a class="btn btn-primary" href="/?path=' + (UrlEnc $full) + '">Clear search</a></div>')
            } else {
                [void]$sb.Append('<div class="empty"><div class="empty-icon">' + (Get-IconSvg 'folder') + '</div><h2>This folder is empty</h2><p>Upload a file or create a new folder to get started.</p></div>')
            }
        } else {
            [void]$sb.Append('<div class="gallery" id="gallery">')
            foreach ($item in $items) {
                [void]$sb.Append((Get-CardHtml $item $searchMode))
            }
            [void]$sb.Append('</div>')
            [void]$sb.Append('<div class="bottom-bar" id="bottomBar"><span id="selectCount">0 selected</span><button class="btn btn-ghost" id="selectAll" type="button">Select all</button><button class="btn btn-danger" id="deleteSelected" type="button">Delete</button><button class="btn btn-ghost" id="cancelSelect" type="button">Cancel</button></div>')
        }
        [void]$sb.Append('</main>')

        $titleName = Get-DisplayName $full
        if ($searchMode) { $titleName = 'Search - ' + $titleName }
        $extra = 'window.PL = { page: "folder", currentPath: ' + (ConvertTo-Json $full -Compress) + ', search: ' + (ConvertTo-Json $q -Compress) + ' };'
        return Get-PageHtml ($titleName + " - SUMAN's PC") $sb.ToString() $extra
    }
    function Send-FileStream($c, [string]$filePath, [bool]$download) {
        $r = $c.Response
        $rq = $c.Request
        if (-not (Test-AllowedPath $filePath)) { Send-Json $c 400 @{ ok = $false; error = 'Invalid path.' }; return }
        $full = Get-NormalizedPath $filePath
        if ($null -eq $full -or -not (Test-Path -LiteralPath $full -PathType Leaf)) { Send-Json $c 404 @{ ok = $false; error = 'File not found.' }; return }
        $info = New-Object System.IO.FileInfo($full)
        $length = $info.Length
        $ext = $info.Extension.ToLowerInvariant()
        $mime = Get-MimeType $ext
        if ($download) {
            $fallback = ($info.Name -replace '[^\x20-\x7E]', '_') -replace '"', '_'
            $utf8Name = [System.Uri]::EscapeDataString($info.Name)
            $r.Headers['Content-Disposition'] = 'attachment; filename="' + $fallback + '"; filename*=UTF-8' + "''" + $utf8Name
            $mime = 'application/octet-stream'
        }
        $r.ContentType = $mime
        $r.Headers['Accept-Ranges'] = 'bytes'
        $r.Headers['Cache-Control'] = 'private, max-age=0, must-revalidate'

        $start = [long]0
        $end = [long]($length - 1)
        $isRange = $false
        $rangeHeader = $rq.Headers['Range']
        if (-not [string]::IsNullOrWhiteSpace($rangeHeader) -and $rangeHeader -match '^bytes=(\d*)-(\d*)$') {
            $startStr = $Matches[1]
            $endStr = $Matches[2]
            if ($startStr -eq '' -and $endStr -ne '') {
                $suffix = [long]$endStr
                if ($suffix -le 0) {
                    $r.StatusCode = 416
                    $r.Headers['Content-Range'] = "bytes */$length"
                    $r.ContentLength64 = 0
                    return
                }
                $start = [Math]::Max([long]0, $length - $suffix)
                $end = $length - 1
                $isRange = $true
            } elseif ($startStr -ne '') {
                $start = [long]$startStr
                if ($endStr -ne '') { $end = [long]$endStr } else { $end = $length - 1 }
                if ($end -ge $length) { $end = $length - 1 }
                if ($start -lt 0 -or $start -gt $end -or $start -ge $length) {
                    $r.StatusCode = 416
                    $r.Headers['Content-Range'] = "bytes */$length"
                    $r.ContentLength64 = 0
                    return
                }
                $isRange = $true
            }
        }

        $count = $end - $start + 1
        if ($count -lt 0) { $count = 0 }
        if ($isRange) {
            $r.StatusCode = 206
            $r.Headers['Content-Range'] = "bytes $start-$end/$length"
        } else {
            $r.StatusCode = 200
        }
        $r.ContentLength64 = $count
        if ($rq.HttpMethod -eq 'HEAD') { return }

        $fs = New-Object System.IO.FileStream($full, [System.IO.FileMode]::Open, [System.IO.FileAccess]::Read, [System.IO.FileShare]::ReadWrite)
        try {
            if ($start -gt 0) { [void]$fs.Seek($start, [System.IO.SeekOrigin]::Begin) }
            $buffer = New-Object byte[] 524288
            $remaining = $count
            while ($remaining -gt 0) {
                $toRead = [int][Math]::Min($buffer.Length, $remaining)
                $read = $fs.Read($buffer, 0, $toRead)
                if ($read -le 0) { break }
                $r.OutputStream.Write($buffer, 0, $read)
                $remaining -= $read
            }
        } finally {
            $fs.Dispose()
        }
    }
    function Send-Thumbnail($c, [string]$filePath, [int]$width) {
        if (-not (Test-AllowedPath $filePath)) { Send-Json $c 400 @{ ok = $false; error = 'Invalid path.' }; return }
        $full = Get-NormalizedPath $filePath
        if ($null -eq $full -or -not (Test-Path -LiteralPath $full -PathType Leaf)) { Send-Json $c 404 @{ ok = $false; error = 'Not found.' }; return }
        $ext = [System.IO.Path]::GetExtension($full).ToLowerInvariant()
        if ($ext -notin @('.jpg','.jpeg','.png','.gif','.webp','.bmp','.jfif')) {
            Send-Json $c 415 @{ ok = $false; error = 'No thumbnail for this file type.' }
            return
        }
        if ($width -lt 64) { $width = 64 }
        if ($width -gt 640) { $width = 640 }
        $info = New-Object System.IO.FileInfo($full)
        $keyText = $full + '|' + $info.LastWriteTimeUtc.Ticks + '|' + $width
        $sha = [System.Security.Cryptography.SHA256]::Create()
        $hash = $sha.ComputeHash([System.Text.Encoding]::UTF8.GetBytes($keyText))
        $sha.Dispose()
        $key = ([BitConverter]::ToString($hash)).Replace('-', '').ToLowerInvariant()
        $cacheFile = Join-Path $cfg.ThumbCache ($key + '.jpg')
        if (-not (Test-Path -LiteralPath $cacheFile)) {
            $img = $null
            $bmp = $null
            $g = $null
            $ms = $null
            try {
                $img = [System.Drawing.Image]::FromFile($full)
                $ratio = [Math]::Min(1.0, $width / [double]$img.Width)
                $nw = [Math]::Max(1, [int]($img.Width * $ratio))
                $nh = [Math]::Max(1, [int]($img.Height * $ratio))
                $bmp = New-Object System.Drawing.Bitmap($nw, $nh)
                $g = [System.Drawing.Graphics]::FromImage($bmp)
                $g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
                $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::HighQuality
                $g.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
                $g.DrawImage($img, 0, 0, $nw, $nh)
                $ms = New-Object System.IO.MemoryStream
                $jpeg = $null
                foreach ($enc in [System.Drawing.Imaging.ImageCodecInfo]::GetImageEncoders()) {
                    if ($enc.MimeType -eq 'image/jpeg') { $jpeg = $enc; break }
                }
                if ($null -eq $jpeg) { throw 'JPEG encoder not available.' }
                $ep = New-Object System.Drawing.Imaging.EncoderParameters(1)
                $ep.Param[0] = New-Object System.Drawing.Imaging.EncoderParameter([System.Drawing.Imaging.Encoder]::Quality, [long]82)
                $bmp.Save($ms, $jpeg, $ep)
                $tmp = $cacheFile + '.' + [guid]::NewGuid().ToString('N') + '.tmp'
                [System.IO.File]::WriteAllBytes($tmp, $ms.ToArray())
                Move-Item -LiteralPath $tmp -Destination $cacheFile -Force
            } catch {
                Send-Json $c 415 @{ ok = $false; error = 'Thumbnail could not be generated.' }
                return
            } finally {
                if ($ms) { $ms.Dispose() }
                if ($g) { $g.Dispose() }
                if ($bmp) { $bmp.Dispose() }
                if ($img) { $img.Dispose() }
            }
        }
        $bytes = [System.IO.File]::ReadAllBytes($cacheFile)
        $c.Response.Headers['Cache-Control'] = 'private, max-age=86400'
        Send-Bytes $c 200 'image/jpeg' $bytes
    }
    function Receive-Upload($c) {
        $rq = $c.Request
        if ($rq.HttpMethod -ne 'POST') { Send-Json $c 405 @{ ok = $false; error = 'Method not allowed' }; return }
        $folder = $rq.QueryString['path']
        $name = $rq.QueryString['name']
        if (-not (Test-AllowedPath $folder)) { Send-Json $c 400 @{ ok = $false; error = 'Invalid folder.' }; return }
        $fullFolder = Get-NormalizedPath $folder
        if ($null -eq $fullFolder -or -not (Test-Path -LiteralPath $fullFolder -PathType Container)) { Send-Json $c 404 @{ ok = $false; error = 'Folder not found.' }; return }
        if (Test-ProtectedPath $fullFolder) { Send-Json $c 403 @{ ok = $false; error = 'This location is protected. Choose another folder.' }; return }
        $safeName = Get-SafeName $name
        if ($null -eq $safeName) { Send-Json $c 400 @{ ok = $false; error = 'Invalid file name.' }; return }
        $dest = Get-UniquePath (Join-Path $fullFolder $safeName)
        $buffer = New-Object byte[] 524288
        $fs = $null
        try {
            $fs = New-Object System.IO.FileStream($dest, [System.IO.FileMode]::CreateNew, [System.IO.FileAccess]::Write, [System.IO.FileShare]::None)
            $stream = $rq.InputStream
            while (($read = $stream.Read($buffer, 0, $buffer.Length)) -gt 0) {
                $fs.Write($buffer, 0, $read)
            }
        } catch {
            if ($fs) { $fs.Dispose(); $fs = $null }
            try {
                if (Test-Path -LiteralPath $dest) { Remove-Item -LiteralPath $dest -Force -ErrorAction SilentlyContinue }
            } catch {}
            Send-Json $c 500 @{ ok = $false; error = 'Upload failed: ' + $_.Exception.Message }
            return
        } finally {
            if ($fs) { $fs.Dispose() }
        }
        Send-Json $c 200 @{ ok = $true; name = [System.IO.Path]::GetFileName($dest); path = $dest }
    }
    function Rename-ItemApi($c) {
        $rq = $c.Request
        if ($rq.HttpMethod -ne 'POST') { Send-Json $c 405 @{ ok = $false; error = 'Method not allowed' }; return }
        $body = Get-JsonBody $c
        $rawPath = [string]$body.path
        $newName = Get-SafeName ([string]$body.newName)
        if (-not (Test-AllowedPath $rawPath)) { Send-Json $c 400 @{ ok = $false; error = 'Invalid path.' }; return }
        $full = Get-NormalizedPath $rawPath
        if ($null -eq $full -or -not (Test-Path -LiteralPath $full)) { Send-Json $c 404 @{ ok = $false; error = 'Item not found.' }; return }
        if (Test-ProtectedPath $full) { Send-Json $c 403 @{ ok = $false; error = 'This location is protected.' }; return }
        if ($null -eq $newName) { Send-Json $c 400 @{ ok = $false; error = 'Invalid name. Avoid \\ / : * ? " < > |.' }; return }
        $parent = Split-Path -Parent $full
        if ([string]::IsNullOrEmpty($parent)) { Send-Json $c 400 @{ ok = $false; error = 'This item cannot be renamed.' }; return }
        $dest = Join-Path $parent $newName
        if (Test-Path -LiteralPath $dest) { Send-Json $c 409 @{ ok = $false; error = 'An item with that name already exists.' }; return }
        try {
            Move-Item -LiteralPath $full -Destination $dest -ErrorAction Stop
        } catch {
            Send-Json $c 500 @{ ok = $false; error = 'Rename failed: ' + $_.Exception.Message }
            return
        }
        Send-Json $c 200 @{ ok = $true; path = $dest }
    }
    function New-FolderApi($c) {
        $rq = $c.Request
        if ($rq.HttpMethod -ne 'POST') { Send-Json $c 405 @{ ok = $false; error = 'Method not allowed' }; return }
        $body = Get-JsonBody $c
        $folder = [string]$body.path
        $name = Get-SafeName ([string]$body.name)
        if (-not (Test-AllowedPath $folder)) { Send-Json $c 400 @{ ok = $false; error = 'Invalid folder.' }; return }
        $fullFolder = Get-NormalizedPath $folder
        if ($null -eq $fullFolder -or -not (Test-Path -LiteralPath $fullFolder -PathType Container)) { Send-Json $c 404 @{ ok = $false; error = 'Folder not found.' }; return }
        if (Test-ProtectedPath $fullFolder) { Send-Json $c 403 @{ ok = $false; error = 'This location is protected.' }; return }
        if ($null -eq $name) { Send-Json $c 400 @{ ok = $false; error = 'Invalid folder name.' }; return }
        $dest = Join-Path $fullFolder $name
        if (Test-Path -LiteralPath $dest) { Send-Json $c 409 @{ ok = $false; error = 'An item with that name already exists.' }; return }
        try {
            [void][System.IO.Directory]::CreateDirectory($dest)
        } catch {
            Send-Json $c 500 @{ ok = $false; error = 'Could not create folder: ' + $_.Exception.Message }
            return
        }
        Send-Json $c 200 @{ ok = $true; path = $dest }
    }
    function Remove-ItemsApi($c) {
        $rq = $c.Request
        if ($rq.HttpMethod -ne 'POST') { Send-Json $c 405 @{ ok = $false; error = 'Method not allowed' }; return }
        $body = Get-JsonBody $c
        $paths = @()
        if ($null -ne $body.paths) {
            $paths = @($body.paths) | Where-Object { $null -ne $_ -and [string]$_ -ne '' }
        }
        if ($paths.Count -eq 0) { Send-Json $c 400 @{ ok = $false; error = 'No items selected.' }; return }
        $deleted = 0
        $errors = @()
        foreach ($p in $paths) {
            $raw = [string]$p
            if (-not (Test-AllowedPath $raw)) { $errors += 'Invalid path.'; continue }
            $full = Get-NormalizedPath $raw
            if ($null -eq $full -or -not (Test-Path -LiteralPath $full)) { $errors += 'Not found: ' + $raw; continue }
            if (Test-ProtectedPath $full) { $errors += 'Protected location: ' + $raw; continue }
            try {
                $item = Get-Item -LiteralPath $full -Force -ErrorAction Stop
                if ($item.PSIsContainer) {
                    [Microsoft.VisualBasic.FileIO.FileSystem]::DeleteDirectory($full, [Microsoft.VisualBasic.FileIO.UIOption]::OnlyErrorDialogs, [Microsoft.VisualBasic.FileIO.RecycleOption]::SendToRecycleBin)
                } else {
                    [Microsoft.VisualBasic.FileIO.FileSystem]::DeleteFile($full, [Microsoft.VisualBasic.FileIO.UIOption]::OnlyErrorDialogs, [Microsoft.VisualBasic.FileIO.RecycleOption]::SendToRecycleBin)
                }
                $deleted++
            } catch {
                $errors += $_.Exception.Message
            }
        }
        if ($errors.Count -gt 0 -and $deleted -eq 0) {
            Send-Json $c 403 @{ ok = $false; error = ($errors -join ' ') }
            return
        }
        Send-Json $c 200 @{ ok = $true; deleted = $deleted; errors = $errors }
    }

    try {
        $path = $req.Url.AbsolutePath
        if ($path -eq '/favicon.ico') {
            $res.StatusCode = 204
            $res.ContentLength64 = 0
            return
        }
        if ($path -eq '/login') {
            if ($req.HttpMethod -eq 'GET') {
                if (Test-Auth $ctx) { Redirect $ctx '/'; return }
                Send-Html $ctx 200 (Get-LoginPage)
                return
            }
            Send-Json $ctx 405 @{ ok = $false; error = 'Method not allowed' }
            return
        }
        if ($path -eq '/api/login') {
            if ($req.HttpMethod -ne 'POST') { Send-Json $ctx 405 @{ ok = $false; error = 'Method not allowed' }; return }
            $body = Get-JsonBody $ctx
            $password = [string]$body.password
            if (-not (Test-Password $password)) {
                Start-Sleep -Milliseconds 500
                Send-Json $ctx 401 @{ ok = $false; error = 'Incorrect password.' }
                return
            }
            $token = New-SessionToken
            $sessions[$token] = [datetime]::UtcNow.AddDays(30)
            Set-SessionCookie $ctx $token 2592000
            Send-Json $ctx 200 @{ ok = $true }
            return
        }

        if (-not (Test-Auth $ctx)) {
            if ($path.StartsWith('/api/')) { Send-Json $ctx 401 @{ ok = $false; error = 'Not signed in.' } }
            else { Redirect $ctx '/login' }
            return
        }

        if ($path -eq '/api/logout') {
            $token = Get-SessionToken $ctx
            if (-not [string]::IsNullOrEmpty($token) -and $sessions.ContainsKey($token)) {
                $removed = [datetime]::MinValue
                [void]$sessions.TryRemove($token, [ref]$removed)
            }
            Set-SessionCookie $ctx '' 0
            Send-Json $ctx 200 @{ ok = $true }
            return
        }
        if ($path -eq '/') {
            if ($req.HttpMethod -ne 'GET') { Send-Json $ctx 405 @{ ok = $false; error = 'Method not allowed' }; return }
            $p = $req.QueryString['path']
            $q = $req.QueryString['q']
            if ([string]::IsNullOrWhiteSpace($p)) {
                Send-Html $ctx 200 (Get-HomePage)
            } else {
                Send-Html $ctx 200 (Get-FolderPage $p $q)
            }
            return
        }
        if ($path -eq '/thumb') {
            $p = $req.QueryString['path']
            $w = 360
            [void][int]::TryParse([string]$req.QueryString['w'], [ref]$w)
            Send-Thumbnail $ctx $p $w
            return
        }
        if ($path -eq '/stream') {
            Send-FileStream $ctx $req.QueryString['path'] $false
            return
        }
        if ($path -eq '/download') {
            Send-FileStream $ctx $req.QueryString['path'] $true
            return
        }
        if ($path -eq '/api/upload') { Receive-Upload $ctx; return }
        if ($path -eq '/api/rename') { Rename-ItemApi $ctx; return }
        if ($path -eq '/api/mkdir') { New-FolderApi $ctx; return }
        if ($path -eq '/api/delete') { Remove-ItemsApi $ctx; return }

        Send-Json $ctx 404 @{ ok = $false; error = 'Not found' }
    } catch {
        try { Send-Json $ctx 500 @{ ok = $false; error = $_.Exception.Message } } catch {}
    } finally {
        try { $ctx.Response.Close() } catch {}
    }
}

Initialize-Password

$listener = New-Object System.Net.HttpListener
$listener.Prefixes.Add("http://+:$Port/")
try {
    $listener.Start()
} catch {
    Write-Host ''
    Write-Host 'Could not start the server on port ' $Port -ForegroundColor Red
    Write-Host $_.Exception.Message -ForegroundColor Red
    Write-Host 'Close any other program using the port, or run ShareFiles.bat as administrator.' -ForegroundColor Yellow
    exit 1
}

$pool = [runspacefactory]::CreateRunspacePool(1, 32)
$pool.Open()
$jobs = New-Object System.Collections.ArrayList

Write-Host ''
Write-Host "SUMAN's PC server is running." -ForegroundColor Green
Write-Host ('Port: ' + $Port) -ForegroundColor Gray
try {
    $addresses = Get-NetIPAddress -AddressFamily IPv4 -ErrorAction SilentlyContinue |
        Where-Object { $_.IPAddress -notlike '127.*' -and $_.IPAddress -notlike '169.254.*' } |
        Select-Object -ExpandProperty IPAddress -Unique
    foreach ($ip in $addresses) {
        Write-Host ('  http://' + $ip + ':' + $Port) -ForegroundColor Cyan
    }
} catch {
    Write-Host ('  http://192.168.0.155:' + $Port) -ForegroundColor Cyan
}
Write-Host ''
Write-Host 'Keep this window open. Press Ctrl+C to stop the server.' -ForegroundColor Gray
Write-Host ''

try {
    while ($listener.IsListening) {
        $context = $listener.GetContext()
        $ps = [powershell]::Create()
        $ps.RunspacePool = $pool
        [void]$ps.AddScript($HandlerScript.ToString()).AddArgument($context).AddArgument($Config)
        [void]$ps.BeginInvoke()
        [void]$jobs.Add($ps)
        if ($jobs.Count -gt 64) {
            for ($i = $jobs.Count - 1; $i -ge 0; $i--) {
                if ($jobs[$i].InvocationStateInfo.State -ne 'Running') {
                    $jobs[$i].Dispose()
                    $jobs.RemoveAt($i)
                }
            }
        }
    }
} finally {
    try { $listener.Stop() } catch {}
    try { $listener.Close() } catch {}
    try { $pool.Close() } catch {}
    try { $pool.Dispose() } catch {}
    foreach ($job in $jobs) { try { $job.Dispose() } catch {} }
}
