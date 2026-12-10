# docs/TODO.md 의 할 일 목록(TODO:START ~ TODO:END 사이)을 README.md 의 같은 자리에 그대로 복사한다.
# 왜: README와 TODO가 "항상 같은 내용"이어야 해서(대표 요청 2026-12-10), 손으로 두 번 고치지 않고 원본 하나(TODO.md)만 고친 뒤 이 스크립트로 맞춘다.
# 실행: powershell -ExecutionPolicy Bypass -File scripts\sync-todo.ps1

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$todoPath = Join-Path $root 'docs\TODO.md'
$readmePath = Join-Path $root 'README.md'
$utf8 = New-Object System.Text.UTF8Encoding($false)   # BOM 없는 UTF-8 (GitHub에서 깨지지 않게)

$todo = [IO.File]::ReadAllText($todoPath, $utf8)
$readme = [IO.File]::ReadAllText($readmePath, $utf8)

$pattern = '(?s)<!-- TODO:START -->.*?<!-- TODO:END -->'
$block = [regex]::Match($todo, $pattern)
if (-not $block.Success) { throw 'docs/TODO.md 에 TODO:START / TODO:END 표시가 없습니다.' }
if (-not [regex]::IsMatch($readme, $pattern)) { throw 'README.md 에 TODO:START / TODO:END 표시가 없습니다.' }

# 바꿀 글에 $ 가 있어도 그대로 들어가게 MatchEvaluator 사용
$new = [regex]::Replace($readme, $pattern, [System.Text.RegularExpressions.MatchEvaluator]{ param($m) $block.Value })
if ($new -ne $readme) {
    [IO.File]::WriteAllText($readmePath, $new, $utf8)
    'README.md 할 일 목록을 TODO.md와 같게 맞췄습니다.'
} else {
    'README.md 는 이미 TODO.md와 같습니다.'
}
