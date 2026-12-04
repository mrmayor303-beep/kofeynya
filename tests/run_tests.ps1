<#
Автотесты «Кофейни»: боты играют в игру без окна (--headless) и проверяют результат.

Запуск (Windows PowerShell):
    powershell -ExecutionPolicy Bypass -File tests\run_tests.ps1 -Godot "C:\путь\Godot_v4.7-stable_win64.exe"

Как устроено: проект копируется во временную папку (ваш .godot и сохранения не трогаются),
бот подключается автозагрузкой через override.cfg, сохранения пишутся в отдельную папку
пользователя "coffee_tests". Тест не пройден, если бот не напечатал ожидаемое
или в выводе есть SCRIPT ERROR / ERROR.
#>
param(
    [string]$Godot = $(if ($env:GODOT) { $env:GODOT } else { "godot" }),
    [string[]]$Only = @()
)

$ErrorActionPreference = "Stop"
$project = Split-Path -Parent $PSScriptRoot
$work = Join-Path ([IO.Path]::GetTempPath()) "coffee_tests_project"
$logs = Join-Path ([IO.Path]::GetTempPath()) "coffee_tests_logs"
$userDir = if ($env:APPDATA) { Join-Path $env:APPDATA "coffee_tests" } else { Join-Path $HOME ".local/share/coffee_tests" }

# имя, бот, кадров до выхода, аргументы бота, что должно быть в выводе, чего быть не должно
$tests = @(
    @{ Name = "cafe_play";      Bot = "cafe_play";      Frames = 6000;  Args = @(); Expect = @('BOT served=[1-9]') },
    @{ Name = "cafe_fuzz";      Bot = "cafe_fuzz";      Frames = 6000;  Args = @(); Expect = @('^FUZZ ') },
    @{ Name = "save_write";     Bot = "save_roundtrip"; Frames = 600;   Args = @('mode=write'); Expect = @('SAVE write:') },
    @{ Name = "save_read";      Bot = "save_roundtrip"; Frames = 600;   Args = @('mode=read'); Expect = @('SAVE read: day=3 day_time=0\.60', '"m": 6', 'json=true', 'SAVE after start: day=3'); KeepSave = $true },
    @{ Name = "save_legacy";    Bot = "save_roundtrip"; Frames = 600;   Args = @('mode=legacy'); Expect = @('SAVE legacy written') },
    @{ Name = "save_migrate";   Bot = "save_roundtrip"; Frames = 600;   Args = @('mode=read'); Expect = @('SAVE read: day=5 ', 'coins=777', '"m": 2', 'json=true'); KeepSave = $true },
    @{ Name = "save_evil";      Bot = "save_roundtrip"; Frames = 600;   Args = @('mode=evil'); Expect = @('SAVE evil written') },
    @{ Name = "save_evil_read"; Bot = "save_roundtrip"; Frames = 600;   Args = @('mode=read'); Expect = @('SAVE read: day=1 ', 'coins=0'); Reject = @('EVIL CODE RAN'); KeepSave = $true },
    @{ Name = "game_over";      Bot = "game_over";      Frames = 40000; Args = @(); Expect = @('GO game_over at', 'GO after restart: rating=3\.00', 'GO final: served=[1-9]') },
    @{ Name = "runner_level";   Bot = "runner_level";   Frames = 20000; Args = @('level=0'); Expect = @('result=done') },
    @{ Name = "runner_fuzz";    Bot = "runner_fuzz";    Frames = 8000;  Args = @(); Expect = @('^RFUZZ ') },
    @{ Name = "runner_climb";   Bot = "runner_climb";   Frames = 3000;  Args = @(); Expect = @('(?s)(ЗАПРЫГНУЛ.*){5}'); Reject = @('НЕ ДОСТАЛ') },
    @{ Name = "menu_modes";     Bot = "menu_modes";     Frames = 600;   Args = @(); Expect = @('panel_visible=true', 'runner_loaded=true') }
)
if ($Only.Count -gt 0) { $tests = $tests | Where-Object { $Only -contains $_.Name } }

function Invoke-Godot([string[]]$GodotArgs, [string]$Name) {
    $out = Join-Path $logs "$Name.out"
    $err = Join-Path $logs "$Name.err"
    $p = Start-Process -FilePath $Godot -ArgumentList $GodotArgs -Wait -NoNewWindow -PassThru `
        -RedirectStandardOutput $out -RedirectStandardError $err
    return ((Get-Content $out, $err -Encoding UTF8) -join "`n")
}

# 1. копия проекта без кэша и тестов
if (Test-Path $work) { Remove-Item -Recurse -Force $work }
New-Item -ItemType Directory -Force $work, $logs | Out-Null
Get-ChildItem $project -Force | Where-Object { $_.Name -notin @('.godot', 'tests', '.git') } |
    ForEach-Object { Copy-Item $_.FullName (Join-Path $work $_.Name) -Recurse -Force }
@"
[application]

config/use_custom_user_dir=true
config/custom_user_dir_name="coffee_tests"

[autoload]

Bot="*res://bot.gd"
"@ | Set-Content (Join-Path $work "override.cfg") -Encoding UTF8
Copy-Item (Join-Path $PSScriptRoot "bots/cafe_play.gd") (Join-Path $work "bot.gd")

# 2. импорт (два прохода: первый строит кэш, второй должен пройти без ошибок)
Write-Host "Импорт проекта..."
$null = Invoke-Godot @('--headless', '--editor', '--path', "`"$work`"", '--quit-after', '300') "import1"
$imp = Invoke-Godot @('--headless', '--editor', '--path', "`"$work`"", '--quit-after', '300') "import2"
$failed = 0
$impErr = @($imp -split "`n" | Where-Object { $_ -match 'SCRIPT ERROR|^ERROR:' })
if ($impErr.Count -gt 0) { $failed++; Write-Host "FAIL import: $($impErr[0])" -ForegroundColor Red } else { Write-Host "ok   import" -ForegroundColor Green }

# 3. тесты
foreach ($t in $tests) {
    Copy-Item (Join-Path $PSScriptRoot "bots/$($t.Bot).gd") (Join-Path $work "bot.gd") -Force
    if (-not $t.KeepSave -and (Test-Path $userDir)) { Remove-Item -Recurse -Force $userDir }
    $a = @('--headless', '--path', "`"$work`"", '--quit-after', "$($t.Frames)")
    if ($t.Args.Count -gt 0) { $a += '--'; $a += $t.Args }
    $text = Invoke-Godot $a $t.Name
    $problems = @()
    foreach ($line in ($text -split "`n")) {
        if ($line -match 'SCRIPT ERROR|^ERROR:' -and $line -notmatch 'still in use at exit') { $problems += $line.Trim() }
    }
    foreach ($e in $t.Expect) { if ($text -notmatch "(?m)$e") { $problems += "нет в выводе: $e" } }
    foreach ($r in @($t.Reject)) { if ($r -and $text -match $r) { $problems += "в выводе есть: $r" } }
    if ($problems.Count -eq 0) {
        Write-Host ("ok   {0}" -f $t.Name) -ForegroundColor Green
    } else {
        $failed++
        Write-Host ("FAIL {0}: {1}" -f $t.Name, $problems[0]) -ForegroundColor Red
    }
}
if (Test-Path $userDir) { Remove-Item -Recurse -Force $userDir }
Write-Host ""
Write-Host "Логи: $logs"
if ($failed -gt 0) { Write-Host "Не пройдено: $failed" -ForegroundColor Red; exit 1 }
Write-Host "Все тесты пройдены" -ForegroundColor Green
