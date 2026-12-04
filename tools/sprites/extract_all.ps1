# Вырезает кадры всех персонажей из docs/art_source/sprites_12.jpg в tools/sprites/frames/.
# Запуск из папки проекта:  powershell -File tools/sprites/extract_all.ps1 -Godot <путь к godot.exe>
param([string]$Godot)
$proj = (Resolve-Path "$PSScriptRoot\..\..").Path
$sheet = "$proj\docs\art_source\sprites_12.jpg"
$tool = "$PSScriptRoot\extract_frames.gd"
# префикс, x, y, ширина, высота ряда на листе
$rows = @(
    @('stu', 0, 262, 1536, 148),   # Студент
    @('int', 0, 530, 1536, 150),   # Интеллектуал (парень в очках)
    @('fre', 0, 672, 1536, 165),   # Фрилансер (рыжая)
    @('tou', 0, 835, 1536, 189),   # Турист (бородач в кепке)
    @('ln', 0, 0, 1536, 258)       # верхний ряд: отсюда бариста (кадр 07)
)
foreach ($r in $rows) {
    $dir = if ($r[0] -eq 'ln') { 'line' } else { $r[0] }
    $out = "$PSScriptRoot\frames\$dir"
    if (Test-Path $out) { Remove-Item -Recurse -Force $out }
    & $Godot --headless --script $tool -- $sheet $out $r[0] $r[1] $r[2] $r[3] $r[4] | Select-String 'frames:'
}
