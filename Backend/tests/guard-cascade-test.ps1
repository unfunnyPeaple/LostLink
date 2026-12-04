<#
.SYNOPSIS
    Testy blokady konta (AccessGuard) i usuwania użytkownika razem z ogłoszeniami (ON DELETE CASCADE).

.DESCRIPTION
    Wysyła żądania do działającej aplikacji i sprawdza kody odpowiedzi.
    Dane admina czyta z pliku .env (ADMIN_EMAIL, ADMIN_PASSWORD).
    Tworzy dwóch użytkowników testowych (Anna i Bartek) i na końcu ich usuwa.

.EXAMPLE
    powershell -ExecutionPolicy Bypass -File tests\guard-cascade-test.ps1

.EXAMPLE
    powershell -ExecutionPolicy Bypass -File tests\guard-cascade-test.ps1 -BaseUrl http://localhost:9090
#>
param(
    [string]$BaseUrl = "http://localhost:8080",
    [string]$EnvFile = (Join-Path $PSScriptRoot "..\.env")
)

$ErrorActionPreference = "Stop"
$script:passed = 0
$script:failed = 0

# ---------------------------------------------------------------------------
# Funkcje pomocnicze (te same co w user-test.ps1 + wysyłanie zdjęcia)
# ---------------------------------------------------------------------------

function Read-EnvFile([string]$Path) {
    if (-not (Test-Path $Path)) {
        throw "Nie znaleziono pliku .env: $Path"
    }
    $values = @{}
    foreach ($line in Get-Content $Path) {
        if ($line -match '^\s*([A-Z_][A-Z0-9_]*)\s*=\s*(.*)$') {
            $values[$Matches[1]] = $Matches[2].Trim().Trim('"')
        }
    }
    return $values
}

# Wysyła żądanie i zwraca { Status, Text, Json }.
# Body JSON podajesz jako hashtable, a plik (np. zdjęcie) przez -File i -ContentType.
function Invoke-Api {
    param([string]$Method, [string]$Path, $Body = $null, [string]$Token = $null,
          [string]$File = $null, [string]$ContentType = $null)

    $responseFile = New-TemporaryFile
    $requestFile = $null
    $curlArgs = @("-s", "-o", $responseFile.FullName, "-w", "%{http_code}", "-X", $Method, "$BaseUrl$Path")

    if ($Token) {
        $curlArgs += @("-H", "Authorization: Bearer $Token")
    }
    if ($File) {
        $curlArgs += @("-H", "Content-Type: $ContentType", "--data-binary", "@$File")
    }
    elseif ($null -ne $Body) {
        $requestFile = New-TemporaryFile
        ($Body | ConvertTo-Json -Compress) | Set-Content -Path $requestFile.FullName -NoNewline -Encoding UTF8
        $curlArgs += @("-H", "Content-Type: application/json", "--data-binary", "@$($requestFile.FullName)")
    }

    try {
        $status = [int](curl.exe @curlArgs)
        $text = Get-Content -Path $responseFile.FullName -Raw -Encoding UTF8
        $json = $null
        if ($text) {
            try { $json = $text | ConvertFrom-Json } catch { $json = $null }
        }
        return [pscustomobject]@{ Status = $status; Text = $text; Json = $json }
    }
    finally {
        Remove-Item $responseFile.FullName
        if ($requestFile) { Remove-Item $requestFile.FullName }
    }
}

# Wysyła żądanie, porównuje status z oczekiwanym i wypisuje [OK] / [FAIL].
function Test-Api {
    param(
        [string]$Name,
        [int]$Expected,
        [string]$Method,
        [string]$Path,
        $Body = $null,
        [string]$Token = $null,
        [string]$File = $null,
        [string]$ContentType = $null,
        [switch]$PassThru
    )

    $response = Invoke-Api -Method $Method -Path $Path -Body $Body -Token $Token -File $File -ContentType $ContentType
    Report $Name ($response.Status -eq $Expected) "oczekiwano $Expected, jest $($response.Status)" $response.Status $response.Text

    if ($PassThru) { return $response }
}

# Sprawdzenie warunku, który nie jest kodem HTTP (np. "ogłoszenia nie ma na liście").
function Test-True([string]$Name, [bool]$Condition) {
    Report $Name $Condition "warunek niespełniony" "tak" $null
}

function Report([string]$Name, [bool]$Ok, [string]$FailInfo, $OkInfo, $Details) {
    if ($Ok) {
        $script:passed++
        Write-Host ("  [OK]   {0,-60} {1}" -f $Name, $OkInfo) -ForegroundColor Green
    }
    else {
        $script:failed++
        Write-Host ("  [FAIL] {0,-60} {1}" -f $Name, $FailInfo) -ForegroundColor Red
        if ($Details) { Write-Host "         $Details" -ForegroundColor DarkGray }
    }
}

function Section([string]$Title) {
    Write-Host "`n== $Title ==" -ForegroundColor Cyan
}

function Require([object]$Value, [string]$What) {
    if (-not $Value) {
        Write-Host "`nPrzerwano: brak $What - dalsze testy nie mają sensu." -ForegroundColor Red
        exit 1
    }
}

# ---------------------------------------------------------------------------
# Dane testowe
# ---------------------------------------------------------------------------

$envValues = Read-EnvFile $EnvFile
$adminEmail = $envValues["ADMIN_EMAIL"]
$adminPassword = $envValues["ADMIN_PASSWORD"]
Require $adminEmail "ADMIN_EMAIL w .env"
Require $adminPassword "ADMIN_PASSWORD w .env"

$suffix = Get-Date -Format "HHmmss"
$annaEmail = "anna$suffix@test.pl"
$bartekEmail = "bartek$suffix@test.pl"
$password = "TestoweHaslo123"

# Data znalezienia musi być w przeszłości
$yesterday = (Get-Date).ToUniversalTime().AddDays(-1).ToString("yyyy-MM-ddTHH:mm:ssZ")

function New-Listing([string]$Title) {
    return @{
        type        = "FOUND"
        category    = "KEYS"
        title       = $Title
        location    = "Kraków, Rynek"
        date        = $yesterday
        description = "Klucze z brelokiem"
        contact     = "123 456 789"
    }
}

# Najmniejszy poprawny PNG (1x1 px) do testu wrzucania zdjęć
$pngFile = New-TemporaryFile
[IO.File]::WriteAllBytes($pngFile.FullName, [Convert]::FromBase64String(
    "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg=="))

Write-Host "Testy blokady i kaskady: $BaseUrl (Anna: $annaEmail, Bartek: $bartekEmail)" -ForegroundColor White

# ---------------------------------------------------------------------------
# Testy
# ---------------------------------------------------------------------------

Section "1. Przygotowanie: admin, Anna i Bartek"
$health = Test-Api "Health" 200 GET "/api/health" -PassThru
Require ($health.Status -eq 200) "działającej aplikacji pod $BaseUrl"
Test-Api "Rejestracja Anny"   201 POST "/api/auth/register" @{ email = $annaEmail;   password = $password; displayName = "Anna" }
Test-Api "Rejestracja Bartka" 201 POST "/api/auth/register" @{ email = $bartekEmail; password = $password; displayName = "Bartek" }
$admin  = (Test-Api "Logowanie admina"  200 POST "/api/auth/login" @{ email = $adminEmail;  password = $adminPassword } -PassThru).Json.token
$anna   = (Test-Api "Logowanie Anny"    200 POST "/api/auth/login" @{ email = $annaEmail;   password = $password }      -PassThru).Json.token
$bartek = (Test-Api "Logowanie Bartka"  200 POST "/api/auth/login" @{ email = $bartekEmail; password = $password }      -PassThru).Json.token
Require $admin "tokenu admina"
Require $anna "tokenu Anny"
Require $bartek "tokenu Bartka"

$users = (Invoke-Api GET "/api/users" -Token $admin).Json
$annaId   = ($users | Where-Object email -eq $annaEmail).id
$bartekId = ($users | Where-Object email -eq $bartekEmail).id
Require $annaId "id Anny"
Require $bartekId "id Bartka"

Section "2. Aktywna Anna może wszystko"
$listingId = (Test-Api "Dodanie ogłoszenia" 200 POST "/api/listings/add" (New-Listing "Klucze Anny") -Token $anna -PassThru).Json.id
Require $listingId "id ogłoszenia Anny"
Test-Api "Edycja własnego ogłoszenia" 200 PUT  "/api/listings/update" @{ id = $listingId; title = "Klucze Anny (edycja)" } -Token $anna
Test-Api "Wrzucenie zdjęcia"          201 POST "/api/photos/" -Token $anna -File $pngFile.FullName -ContentType "image/png"

Section "3. Właściciel nadal sprawdzany"
Test-Api "Bartek edytuje ogłoszenie Anny" 403 PUT    "/api/listings/update" @{ id = $listingId; title = "Cudze" } -Token $bartek
Test-Api "Bartek usuwa ogłoszenie Anny"   403 DELETE "/api/listings/delete" @{ id = $listingId }                -Token $bartek

Section "4. Zablokowana Anna nic nie zmieni (stary token)"
Test-Api "Admin blokuje Annę"         200 POST   "/api/users/block" @{ id = $annaId; blocked = $true } -Token $admin
Test-Api "Dodanie ogłoszenia"         403 POST   "/api/listings/add" (New-Listing "Nowe klucze")      -Token $anna
Test-Api "Edycja własnego ogłoszenia" 403 PUT    "/api/listings/update" @{ id = $listingId; title = "X" } -Token $anna
Test-Api "Usunięcie własnego ogłoszenia" 403 DELETE "/api/listings/delete" @{ id = $listingId }       -Token $anna
Test-Api "Wrzucenie zdjęcia"          403 POST   "/api/photos/" -Token $anna -File $pngFile.FullName -ContentType "image/png"

Section "5. Zablokowana Anna nadal może czytać"
Test-Api "Publiczna lista ogłoszeń" 200 GET "/api/listings/"
Test-Api "Szczegóły ogłoszenia"     200 GET "/api/listings/$listingId" -Token $anna
Test-Api "Moje ogłoszenia (/my)"    200 GET "/api/listings/my"         -Token $anna

Section "6. Po odblokowaniu znowu działa"
Test-Api "Admin odblokowuje Annę"     200 POST "/api/users/block" @{ id = $annaId; blocked = $false } -Token $admin
Test-Api "Edycja własnego ogłoszenia" 200 PUT  "/api/listings/update" @{ id = $listingId; title = "Klucze Anny" } -Token $anna

Section "7. Usunięcie Anny usuwa jej ogłoszenia (CASCADE)"
Test-Api "Admin usuwa Annę (ma ogłoszenie)" 204 DELETE "/api/users/delete" @{ id = $annaId } -Token $admin
Test-Api "Szczegóły jej ogłoszenia"          404 GET    "/api/listings/$listingId"
$all = (Invoke-Api GET "/api/listings/").Json
Test-True "Ogłoszenia nie ma na publicznej liście" (-not ($all | Where-Object id -eq $listingId))
Test-Api "Token usuniętej Anny"              401 POST   "/api/listings/add" (New-Listing "Duch") -Token $anna

Section "8. Sprzątanie"
Test-Api "Admin usuwa Bartka" 204 DELETE "/api/users/delete" @{ id = $bartekId } -Token $admin
Remove-Item $pngFile.FullName

# ---------------------------------------------------------------------------
# Podsumowanie
# ---------------------------------------------------------------------------

$total = $script:passed + $script:failed
Write-Host ""
if ($script:failed -eq 0) {
    Write-Host "Wszystkie testy przeszły: $script:passed / $total" -ForegroundColor Green
    exit 0
}
else {
    Write-Host "Nie przeszło: $script:failed / $total" -ForegroundColor Red
    exit 1
}
