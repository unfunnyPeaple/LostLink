<#
.SYNOPSIS
    Uruchamia po kolei wszystkie testy API (pliki *-test.ps1 z tego folderu) i pokazuje podsumowanie.

.EXAMPLE
    powershell -ExecutionPolicy Bypass -File tests\run-all-tests.ps1

.EXAMPLE
    powershell -ExecutionPolicy Bypass -File tests\run-all-tests.ps1 -BaseUrl http://localhost:9090
#>
param(
    [string]$BaseUrl = "http://localhost:8080"
)

# Ten sam PowerShell, w którym uruchomiono skrypt (powershell.exe albo pwsh)
$shell = (Get-Process -Id $PID).Path
$tests = Get-ChildItem -Path $PSScriptRoot -Filter "*-test.ps1" | Sort-Object Name
$results = @()

foreach ($test in $tests) {
    Write-Host "`n################ $($test.Name) ################" -ForegroundColor Magenta
    & $shell -NoProfile -ExecutionPolicy Bypass -File $test.FullName -BaseUrl $BaseUrl
    $results += [pscustomobject]@{ Name = $test.Name; Passed = ($LASTEXITCODE -eq 0) }
}

Write-Host "`n================ Podsumowanie ================" -ForegroundColor White
foreach ($result in $results) {
    if ($result.Passed) {
        Write-Host ("  [OK]   {0}" -f $result.Name) -ForegroundColor Green
    }
    else {
        Write-Host ("  [FAIL] {0}" -f $result.Name) -ForegroundColor Red
    }
}

$failed = @($results | Where-Object { -not $_.Passed }).Count
Write-Host ""
if ($failed -eq 0) {
    Write-Host "Wszystkie pliki testów przeszły: $($results.Count) / $($results.Count)" -ForegroundColor Green
    exit 0
}
else {
    Write-Host "Nie przeszło plików: $failed / $($results.Count)" -ForegroundColor Red
    exit 1
}
