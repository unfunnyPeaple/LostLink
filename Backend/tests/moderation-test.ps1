<#
.SYNOPSIS
    Testy moderacji ogłoszeń przez admina: ukrywanie, odkrywanie, lista ukrytych i usuwanie cudzych ogłoszeń.

.DESCRIPTION
    Wysyła żądania do działającej aplikacji i sprawdza kody odpowiedzi.
    Dane admina czyta z pliku .env (ADMIN_EMAIL, ADMIN_PASSWORD).
    Tworzy dwóch użytkowników testowych (Filip - autor, Gosia - ktoś obcy) i na końcu ich usuwa.

.EXAMPLE
    powershell -ExecutionPolicy Bypass -File tests\moderation-test.ps1

.EXAMPLE
    powershell -ExecutionPolicy Bypass -File tests\moderation-test.ps1 -BaseUrl http://localhost:9090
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
$filipEmail = "filip$suffix@test.pl"
$gosiaEmail = "gosia$suffix@test.pl"
$password = "TestoweHaslo123"
$yesterday = (Get-Date).ToUniversalTime().AddDays(-1).ToString("yyyy-MM-ddTHH:mm:ssZ")

function New-Listing([string]$Title) {
    return @{
        type        = "FOUND"
        category    = "DOCUMENTS"
        title       = $Title
        location    = "Kraków, Dworzec"
        date        = $yesterday
        description = "Dowód osobisty"
        contact     = "123 456 789"
    }
}

# Czy ogłoszenie o danym id jest na liście zwróconej przez API
function Test-OnList($List, [string]$Id) {
    return [bool]($List | Where-Object id -eq $Id)
}

Write-Host "Testy moderacji: $BaseUrl (Filip: $filipEmail, Gosia: $gosiaEmail)" -ForegroundColor White

# ---------------------------------------------------------------------------
# Testy
# ---------------------------------------------------------------------------

Section "1. Przygotowanie"
$health = Test-Api "Health" 200 GET "/api/health" -PassThru
Require ($health.Status -eq 200) "działającej aplikacji pod $BaseUrl"
Test-Api "Rejestracja Filipa" 201 POST "/api/auth/register" @{ email = $filipEmail; password = $password; displayName = "Filip" }
Test-Api "Rejestracja Gosi"   201 POST "/api/auth/register" @{ email = $gosiaEmail; password = $password; displayName = "Gosia" }
$admin = (Test-Api "Logowanie admina" 200 POST "/api/auth/login" @{ email = $adminEmail; password = $adminPassword } -PassThru).Json.token
$filip = (Test-Api "Logowanie Filipa" 200 POST "/api/auth/login" @{ email = $filipEmail; password = $password }      -PassThru).Json.token
$gosia = (Test-Api "Logowanie Gosi"   200 POST "/api/auth/login" @{ email = $gosiaEmail; password = $password }      -PassThru).Json.token
Require $admin "tokenu admina"
Require $filip "tokenu Filipa"
Require $gosia "tokenu Gosi"

$listingId = (Test-Api "Ogłoszenie Filipa"        200 POST "/api/listings/add" (New-Listing "Dowód osobisty") -Token $filip -PassThru).Json.id
$secondId  = (Test-Api "Drugie ogłoszenie Filipa" 200 POST "/api/listings/add" (New-Listing "Legitymacja")    -Token $filip -PassThru).Json.id
Require $listingId "id ogłoszenia"
Require $secondId "id drugiego ogłoszenia"
Test-True "Publiczna lista działa i ma ogłoszenie" (Test-OnList (Invoke-Api GET "/api/listings/").Json $listingId)

Section "2. Tylko admin moderuje"
Test-Api "Ukrycie bez tokenu"        401 POST "/api/listings/hide" @{ id = $listingId; hidden = $true }
Test-Api "Ukrycie jako user (Gosia)" 403 POST "/api/listings/hide" @{ id = $listingId; hidden = $true } -Token $gosia
Test-Api "Ukrycie własnego (Filip)"  403 POST "/api/listings/hide" @{ id = $listingId; hidden = $true } -Token $filip
Test-Api "Lista ukrytych bez tokenu" 401 GET  "/api/listings/hidden"
Test-Api "Lista ukrytych jako user"  403 GET  "/api/listings/hidden" -Token $gosia

Section "3. Złe dane przy ukrywaniu"
Test-Api "Brak pola hidden"        400 POST "/api/listings/hide" @{ id = $listingId }                                   -Token $admin
Test-Api "Brak pola id"            400 POST "/api/listings/hide" @{ hidden = $true }                                    -Token $admin
Test-Api "Zły format UUID"         400 POST "/api/listings/hide" @{ id = "to-nie-uuid"; hidden = $true }                -Token $admin
Test-Api "Nieistniejące ogłoszenie" 404 POST "/api/listings/hide" @{ id = [guid]::NewGuid().ToString(); hidden = $true } -Token $admin

Section "4. Ukrycie ogłoszenia"
$hidden = (Test-Api "Admin ukrywa ogłoszenie" 200 POST "/api/listings/hide" @{ id = $listingId; hidden = $true } -Token $admin -PassThru).Json
Test-True "Odpowiedź: hiddenByAdmin = true" ($hidden.hiddenByAdmin -eq $true)
Test-True "Znika z publicznej listy" (-not (Test-OnList (Invoke-Api GET "/api/listings/").Json $listingId))
Test-True "Drugie ogłoszenie zostaje na liście" (Test-OnList (Invoke-Api GET "/api/listings/").Json $secondId)
Test-Api "Szczegóły bez tokenu"       404 GET "/api/listings/$listingId"
Test-Api "Szczegóły jako Gosia"       404 GET "/api/listings/$listingId" -Token $gosia
$asAuthor = (Test-Api "Szczegóły jako autor" 200 GET "/api/listings/$listingId" -Token $filip -PassThru).Json
Test-True "Autor widzi flagę hiddenByAdmin" ($asAuthor.hiddenByAdmin -eq $true)
Test-Api "Szczegóły jako admin"       200 GET "/api/listings/$listingId" -Token $admin
$mine = (Test-Api "/my autora" 200 GET "/api/listings/my" -Token $filip -PassThru).Json
Test-True "Autor ma ukryte ogłoszenie w /my z flagą" (($mine | Where-Object id -eq $listingId).hiddenByAdmin -eq $true)
$hiddenList = (Test-Api "Lista ukrytych (admin)" 200 GET "/api/listings/hidden" -Token $admin -PassThru).Json
Test-True "Ogłoszenie jest na liście ukrytych" (Test-OnList $hiddenList $listingId)
Test-True "Lista ukrytych pokazuje autora" ((($hiddenList | Where-Object id -eq $listingId).displayName) -eq "Filip")
Test-True "Nieukryte nie jest na liście ukrytych" (-not (Test-OnList $hiddenList $secondId))
Test-Api "Ponowne ukrycie (bez zmian)" 200 POST "/api/listings/hide" @{ id = $listingId; hidden = $true } -Token $admin

Section "5. Autor edytuje ukryte ogłoszenie"
$edited = (Test-Api "Edycja przez autora" 200 PUT "/api/listings/update" @{ id = $listingId; title = "Dowód osobisty (poprawiony)" } -Token $filip -PassThru).Json
Test-True "Po edycji nadal ukryte" ($edited.hiddenByAdmin -eq $true)
Test-True "Po edycji nadal poza publiczną listą" (-not (Test-OnList (Invoke-Api GET "/api/listings/").Json $listingId))
Test-Api "Admin nie edytuje cudzego" 403 PUT "/api/listings/update" @{ id = $listingId; title = "Admin" } -Token $admin

Section "6. Odkrycie ogłoszenia"
$shown = (Test-Api "Admin odkrywa ogłoszenie" 200 POST "/api/listings/hide" @{ id = $listingId; hidden = $false } -Token $admin -PassThru).Json
Test-True "Odpowiedź: hiddenByAdmin = false" ($shown.hiddenByAdmin -eq $false)
Test-True "Wraca na publiczną listę" (Test-OnList (Invoke-Api GET "/api/listings/").Json $listingId)
Test-Api "Szczegóły bez tokenu" 200 GET "/api/listings/$listingId"
Test-True "Nie ma go już na liście ukrytych" (-not (Test-OnList (Invoke-Api GET "/api/listings/hidden" -Token $admin).Json $listingId))

Section "7. Usuwanie cudzych ogłoszeń"
Test-Api "Gosia usuwa cudze"            403 DELETE "/api/listings/delete" @{ id = $listingId } -Token $gosia
Test-Api "Admin usuwa cudze"            200 DELETE "/api/listings/delete" @{ id = $listingId } -Token $admin
Test-Api "Szczegóły usuniętego"         404 GET    "/api/listings/$listingId" -Token $filip
Test-Api "Drugie ogłoszenie nietknięte" 200 GET    "/api/listings/$secondId"
Test-Api "Admin usuwa nieistniejące"    404 DELETE "/api/listings/delete" @{ id = [guid]::NewGuid().ToString() } -Token $admin
Test-Api "Admin usuwa ukryte"           200 POST   "/api/listings/hide"   @{ id = $secondId; hidden = $true } -Token $admin
Test-Api "...a potem je usuwa"          200 DELETE "/api/listings/delete" @{ id = $secondId } -Token $admin
Test-True "Filip nie ma już ogłoszeń" (@((Invoke-Api GET "/api/listings/my" -Token $filip).Json).Count -eq 0)

Section "8. Sprzątanie"
$users = (Invoke-Api GET "/api/users" -Token $admin).Json
foreach ($email in @($filipEmail, $gosiaEmail)) {
    $id = ($users | Where-Object email -eq $email).id
    Test-Api "Usunięcie $email" 204 DELETE "/api/users/delete" @{ id = $id } -Token $admin
}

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
