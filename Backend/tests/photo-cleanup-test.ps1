<#
.SYNOPSIS
    Testy sprzątania zdjęć: plik znika z dysku, gdy żadne ogłoszenie go już nie używa.

.DESCRIPTION
    Wysyła żądania do działającej aplikacji i sprawdza kody odpowiedzi.
    Czy plik istnieje, sprawdza przez GET /api/photos/<plik> (200 = jest, 404 = usunięty).
    Dane admina czyta z pliku .env (ADMIN_EMAIL, ADMIN_PASSWORD).
    Tworzy dwóch użytkowników testowych (Kasia i Leon) i na końcu ich usuwa.

.EXAMPLE
    powershell -ExecutionPolicy Bypass -File tests\photo-cleanup-test.ps1

.EXAMPLE
    powershell -ExecutionPolicy Bypass -File tests\photo-cleanup-test.ps1 -BaseUrl http://localhost:9090
#>
param(
    [string]$BaseUrl = "http://localhost:8080",
    [string]$EnvFile = (Join-Path $PSScriptRoot "..\.env")
)

$ErrorActionPreference = "Stop"
$script:passed = 0
$script:failed = 0

# ---------------------------------------------------------------------------
# Funkcje pomocnicze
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
$kasiaEmail = "kasia$suffix@test.pl"
$leonEmail = "leon$suffix@test.pl"
$password = "TestoweHaslo123"
$yesterday = (Get-Date).ToUniversalTime().AddDays(-1).ToString("yyyy-MM-ddTHH:mm:ssZ")

$pngFile = New-TemporaryFile
[IO.File]::WriteAllBytes($pngFile.FullName, [Convert]::FromBase64String(
    "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg=="))

# Wrzuca zdjęcie i zwraca jego adres (np. /api/photos/<uuid>.png)
function Add-Photo([string]$Name, [string]$Token) {
    return (Test-Api "Wrzucenie zdjęcia $Name" 201 POST "/api/photos/" -Token $Token -File $pngFile.FullName -ContentType "image/png" -PassThru).Json.url
}

# Dodaje ogłoszenie ze zdjęciem i zwraca jego id
function Add-Listing([string]$Title, [string]$Photo, [string]$Token) {
    $listing = @{
        type = "FOUND"; category = "BAGS"; title = $Title; location = "Kraków"
        date = $yesterday; description = "Test zdjęć"; contact = "123 456 789"; photo = $Photo
    }
    return (Test-Api "Ogłoszenie: $Title" 200 POST "/api/listings/add" $listing -Token $Token -PassThru).Json.id
}

Write-Host "Testy sprzątania zdjęć: $BaseUrl (Kasia: $kasiaEmail, Leon: $leonEmail)" -ForegroundColor White

# ---------------------------------------------------------------------------
# Testy
# ---------------------------------------------------------------------------

Section "1. Przygotowanie"
$health = Test-Api "Health" 200 GET "/api/health" -PassThru
Require ($health.Status -eq 200) "działającej aplikacji pod $BaseUrl"
Test-Api "Rejestracja Kasi" 201 POST "/api/auth/register" @{ email = $kasiaEmail; password = $password; displayName = "Kasia" }
Test-Api "Rejestracja Leona" 201 POST "/api/auth/register" @{ email = $leonEmail;  password = $password; displayName = "Leon" }
$admin = (Test-Api "Logowanie admina" 200 POST "/api/auth/login" @{ email = $adminEmail; password = $adminPassword } -PassThru).Json.token
$kasia = (Test-Api "Logowanie Kasi"   200 POST "/api/auth/login" @{ email = $kasiaEmail; password = $password }      -PassThru).Json.token
$leon  = (Test-Api "Logowanie Leona"  200 POST "/api/auth/login" @{ email = $leonEmail;  password = $password }      -PassThru).Json.token
Require $admin "tokenu admina"
Require $kasia "tokenu Kasi"
Require $leon "tokenu Leona"

Section "2. Usunięcie ogłoszenia usuwa jego zdjęcie"
$photo1 = Add-Photo "P1" $kasia
$listing1 = Add-Listing "Plecak" $photo1 $kasia
Test-Api "Zdjęcie P1 jest"                  200 GET "$photo1"
Test-Api "Kasia usuwa ogłoszenie"           200 DELETE "/api/listings/delete" @{ id = $listing1 } -Token $kasia
Test-Api "Zdjęcia P1 już nie ma"            404 GET "$photo1"

Section "3. Podmiana i usunięcie zdjęcia w edycji"
$photo2 = Add-Photo "P2" $kasia
$photo3 = Add-Photo "P3" $kasia
$listing2 = Add-Listing "Torba" $photo2 $kasia
Test-Api "Podmiana P2 na P3"                200 PUT "/api/listings/update" @{ id = $listing2; photo = $photo3 } -Token $kasia
Test-Api "Stare zdjęcie P2 usunięte"        404 GET "$photo2"
Test-Api "Nowe zdjęcie P3 jest"             200 GET "$photo3"
Test-Api "Edycja bez zmiany zdjęcia"        200 PUT "/api/listings/update" @{ id = $listing2; title = "Torba skórzana" } -Token $kasia
Test-Api "P3 zostaje po edycji tytułu"      200 GET "$photo3"
Test-Api "Ustawienie tego samego zdjęcia"   200 PUT "/api/listings/update" @{ id = $listing2; photo = $photo3 } -Token $kasia
Test-Api "P3 zostaje (to samo zdjęcie)"     200 GET "$photo3"
Test-Api "Usunięcie zdjęcia (pusty tekst)"  200 PUT "/api/listings/update" @{ id = $listing2; photo = "" } -Token $kasia
Test-Api "P3 usunięte"                      404 GET "$photo3"

Section "4. Zdjęcie używane przez inne ogłoszenie zostaje"
$photo4 = Add-Photo "P4" $kasia
$listing3 = Add-Listing "Walizka Kasi" $photo4 $kasia
$listing4 = Add-Listing "Walizka Leona (to samo zdjęcie)" $photo4 $leon
Test-Api "Kasia usuwa swoje ogłoszenie"     200 DELETE "/api/listings/delete" @{ id = $listing3 } -Token $kasia
Test-Api "P4 zostaje (używa go Leon)"       200 GET "$photo4"
Test-Api "Leon usuwa swoje ogłoszenie"      200 DELETE "/api/listings/delete" @{ id = $listing4 } -Token $leon
Test-Api "Teraz P4 usunięte"                404 GET "$photo4"

Section "5. Admin usuwa cudze ogłoszenie ze zdjęciem"
$photo5 = Add-Photo "P5" $leon
$listing5 = Add-Listing "Saszetka Leona" $photo5 $leon
Test-Api "Admin usuwa ogłoszenie Leona"     200 DELETE "/api/listings/delete" @{ id = $listing5 } -Token $admin
Test-Api "P5 usunięte"                      404 GET "$photo5"

Section "6. Usunięcie użytkownika usuwa zdjęcia jego ogłoszeń"
$photo6 = Add-Photo "P6" $kasia
$photo7 = Add-Photo "P7" $kasia
Add-Listing "Nerka" $photo6 $kasia | Out-Null
Add-Listing "Worek" $photo7 $kasia | Out-Null
Add-Listing "Ogłoszenie bez zdjęcia" $null $kasia | Out-Null
$users = (Invoke-Api GET "/api/users" -Token $admin).Json
$kasiaId = ($users | Where-Object email -eq $kasiaEmail).id
$leonId = ($users | Where-Object email -eq $leonEmail).id
Test-Api "Admin usuwa Kasię"                204 DELETE "/api/users/delete" @{ id = $kasiaId } -Token $admin
Test-Api "P6 usunięte"                      404 GET "$photo6"
Test-Api "P7 usunięte"                      404 GET "$photo7"

Section "7. Sprzątanie"
Test-Api "Admin usuwa Leona" 204 DELETE "/api/users/delete" @{ id = $leonId } -Token $admin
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
