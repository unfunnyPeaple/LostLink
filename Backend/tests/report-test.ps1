<#
.SYNOPSIS
    Testy zgłoszeń nadużyć: zgłaszanie ogłoszeń przez użytkowników, lista dla admina, przyjmowanie i odrzucanie.

.DESCRIPTION
    Wysyła żądania do działającej aplikacji i sprawdza kody odpowiedzi.
    Dane admina czyta z pliku .env (ADMIN_EMAIL, ADMIN_PASSWORD).
    Tworzy trzech użytkowników testowych (Hanna - autorka, Igor i Julia - zgłaszający) i na końcu ich usuwa.

.EXAMPLE
    powershell -ExecutionPolicy Bypass -File tests\report-test.ps1

.EXAMPLE
    powershell -ExecutionPolicy Bypass -File tests\report-test.ps1 -BaseUrl http://localhost:9090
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
$hannaEmail = "hanna$suffix@test.pl"
$igorEmail = "igor$suffix@test.pl"
$juliaEmail = "julia$suffix@test.pl"
$password = "TestoweHaslo123"
$yesterday = (Get-Date).ToUniversalTime().AddDays(-1).ToString("yyyy-MM-ddTHH:mm:ssZ")

function New-Listing([string]$Title) {
    return @{
        type        = "FOUND"
        category    = "ELECTRONICS"
        title       = $Title
        location    = "Kraków, Politechnika"
        date        = $yesterday
        description = "Znalezione w sali"
        contact     = "123 456 789"
    }
}

function Test-OnList($List, [string]$Id) {
    return [bool]($List | Where-Object id -eq $Id)
}

function Find-Report($List, [string]$Id) {
    return $List | Where-Object id -eq $Id
}

Write-Host "Testy zgłoszeń: $BaseUrl (Hanna: $hannaEmail, Igor: $igorEmail, Julia: $juliaEmail)" -ForegroundColor White

# ---------------------------------------------------------------------------
# Testy
# ---------------------------------------------------------------------------

Section "1. Przygotowanie"
$health = Test-Api "Health" 200 GET "/api/health" -PassThru
Require ($health.Status -eq 200) "działającej aplikacji pod $BaseUrl"
Test-Api "Rejestracja Hanny" 201 POST "/api/auth/register" @{ email = $hannaEmail; password = $password; displayName = "Hanna" }
Test-Api "Rejestracja Igora" 201 POST "/api/auth/register" @{ email = $igorEmail;  password = $password; displayName = "Igor" }
Test-Api "Rejestracja Julii" 201 POST "/api/auth/register" @{ email = $juliaEmail; password = $password; displayName = "Julia" }
$admin = (Test-Api "Logowanie admina" 200 POST "/api/auth/login" @{ email = $adminEmail; password = $adminPassword } -PassThru).Json.token
$hanna = (Test-Api "Logowanie Hanny"  200 POST "/api/auth/login" @{ email = $hannaEmail; password = $password }      -PassThru).Json.token
$igor  = (Test-Api "Logowanie Igora"  200 POST "/api/auth/login" @{ email = $igorEmail;  password = $password }      -PassThru).Json.token
$julia = (Test-Api "Logowanie Julii"  200 POST "/api/auth/login" @{ email = $juliaEmail; password = $password }      -PassThru).Json.token
Require $admin "tokenu admina"
Require $hanna "tokenu Hanny"
Require $igor "tokenu Igora"
Require $julia "tokenu Julii"

$listingA = (Test-Api "Ogłoszenie A Hanny" 200 POST "/api/listings/add" (New-Listing "Słuchawki") -Token $hanna -PassThru).Json.id
$listingB = (Test-Api "Ogłoszenie B Hanny" 200 POST "/api/listings/add" (New-Listing "Ładowarka") -Token $hanna -PassThru).Json.id
Require $listingA "id ogłoszenia A"
Require $listingB "id ogłoszenia B"

Section "2. Zgłaszanie - błędy"
Test-Api "Zgłoszenie bez tokenu"        401 POST "/api/reports/create" @{ listingId = $listingA; reason = "SPAM" }
Test-Api "Brak listingId"               400 POST "/api/reports/create" @{ reason = "SPAM" }                                    -Token $igor
Test-Api "Brak powodu"                  400 POST "/api/reports/create" @{ listingId = $listingA }                              -Token $igor
Test-Api "Nieznany powód"               400 POST "/api/reports/create" @{ listingId = $listingA; reason = "NUDNE" }            -Token $igor
Test-Api "Nieistniejące ogłoszenie"     404 POST "/api/reports/create" @{ listingId = [guid]::NewGuid().ToString(); reason = "SPAM" } -Token $igor
Test-Api "Własne ogłoszenie (Hanna)"    403 POST "/api/reports/create" @{ listingId = $listingA; reason = "SPAM" }             -Token $hanna
Test-Api "OTHER bez komentarza"         400 POST "/api/reports/create" @{ listingId = $listingA; reason = "OTHER" }            -Token $igor
Test-Api "OTHER z samymi spacjami"      400 POST "/api/reports/create" @{ listingId = $listingA; reason = "OTHER"; comment = "   " } -Token $igor
Test-Api "Za długi komentarz (501)"     400 POST "/api/reports/create" @{ listingId = $listingA; reason = "SPAM"; comment = ("x" * 501) } -Token $igor

Section "3. Zgłaszanie - poprawne"
$igorReportA = (Test-Api "Igor zgłasza A (SPAM)" 201 POST "/api/reports/create" @{ listingId = $listingA; reason = "SPAM"; comment = "  Reklama  " } -Token $igor -PassThru).Json
Require $igorReportA.id "id zgłoszenia Igora"
Test-True "Status PENDING" ($igorReportA.status -eq "PENDING")
Test-True "Tytuł ogłoszenia i zgłaszający w odpowiedzi" ($igorReportA.listingTitle -eq "Słuchawki" -and $igorReportA.reporterName -eq "Igor")
$hannaIdFromList = ((Invoke-Api GET "/api/users" -Token $admin).Json | Where-Object email -eq $hannaEmail).id
Test-True "Autor ogłoszenia w odpowiedzi (nazwa i id)" ($igorReportA.listingAuthorName -eq "Hanna" -and $igorReportA.listingAuthorId -eq $hannaIdFromList)
Test-True "Komentarz obcięty ze spacji" ($igorReportA.comment -eq "Reklama")
Test-True "Jeszcze nierozpatrzone (handledAt puste)" ($null -eq $igorReportA.handledAt -and $null -eq $igorReportA.handledBy)
Test-Api "Igor zgłasza A drugi raz" 409 POST "/api/reports/create" @{ listingId = $listingA; reason = "FAKE" } -Token $igor
$juliaReportA = (Test-Api "Julia zgłasza A (OTHER z komentarzem)" 201 POST "/api/reports/create" @{ listingId = $listingA; reason = "OTHER"; comment = "Podejrzane" } -Token $julia -PassThru).Json
$igorReportB  = (Test-Api "Igor zgłasza B (bez komentarza)"       201 POST "/api/reports/create" @{ listingId = $listingB; reason = "OFFENSIVE" }                     -Token $igor  -PassThru).Json
Require $juliaReportA.id "id zgłoszenia Julii"
Require $igorReportB.id "id zgłoszenia B"

Section "4. Lista zgłoszeń (admin)"
Test-Api "Lista bez tokenu"     401 GET "/api/reports/"
Test-Api "Lista jako user"      403 GET "/api/reports/" -Token $igor
$all = (Test-Api "Lista wszystkich" 200 GET "/api/reports/" -Token $admin -PassThru).Json
Test-True "Lista dla admina też ma autora ogłoszenia" ((Find-Report $all $igorReportB.id).listingAuthorName -eq "Hanna")
Test-True "Wszystkie 3 nowe zgłoszenia na liście" ((Test-OnList $all $igorReportA.id) -and (Test-OnList $all $juliaReportA.id) -and (Test-OnList $all $igorReportB.id))
$pending = (Test-Api "Filtr ?status=PENDING" 200 GET "/api/reports/?status=PENDING" -Token $admin -PassThru).Json
Test-True "Nowe zgłoszenia są wśród PENDING" (Test-OnList $pending $igorReportB.id)
Test-Api "Filtr małymi literami (?status=pending)" 200 GET "/api/reports/?status=pending" -Token $admin
Test-Api "Nieznany status w filtrze"               400 GET "/api/reports/?status=COKOLWIEK" -Token $admin

Section "5. Odrzucenie zgłoszenia"
Test-Api "Odrzucenie jako user"     403 POST "/api/reports/reject" @{ id = $igorReportB.id }                       -Token $igor
Test-Api "Brak id"                  400 POST "/api/reports/reject" @{ adminNote = "x" }                            -Token $admin
Test-Api "Nieistniejące zgłoszenie" 404 POST "/api/reports/reject" @{ id = [guid]::NewGuid().ToString() }          -Token $admin
Test-Api "Za długa notatka (501)"   400 POST "/api/reports/reject" @{ id = $igorReportB.id; adminNote = ("x" * 501) } -Token $admin
$rejected = (Test-Api "Admin odrzuca zgłoszenie B" 200 POST "/api/reports/reject" @{ id = $igorReportB.id; adminNote = "Nic obraźliwego" } -Token $admin -PassThru).Json
Test-True "Status REJECTED z notatką" ($rejected.status -eq "REJECTED" -and $rejected.adminNote -eq "Nic obraźliwego")
Test-True "Zapisane kto i kiedy rozpatrzył" ($null -ne $rejected.handledBy -and $null -ne $rejected.handledAt)
Test-True "Ogłoszenie B nadal widoczne" (Test-OnList (Invoke-Api GET "/api/listings/").Json $listingB)
Test-Api "Ponowne odrzucenie"       409 POST "/api/reports/reject" @{ id = $igorReportB.id } -Token $admin
Test-Api "Przyjęcie odrzuconego"    409 POST "/api/reports/accept" @{ id = $igorReportB.id } -Token $admin
Test-True "Jest wśród REJECTED" (Test-OnList (Invoke-Api GET "/api/reports/?status=REJECTED" -Token $admin).Json $igorReportB.id)
Test-True "Nie ma go wśród PENDING" (-not (Test-OnList (Invoke-Api GET "/api/reports/?status=PENDING" -Token $admin).Json $igorReportB.id))

Section "6. Przyjęcie zgłoszenia ukrywa ogłoszenie"
Test-Api "Przyjęcie jako user" 403 POST "/api/reports/accept" @{ id = $igorReportA.id } -Token $julia
$accepted = (Test-Api "Admin przyjmuje zgłoszenie A (bez notatki)" 200 POST "/api/reports/accept" @{ id = $igorReportA.id } -Token $admin -PassThru).Json
Test-True "Status ACCEPTED, ogłoszenie ukryte" ($accepted.status -eq "ACCEPTED" -and $accepted.listingHidden -eq $true)
Test-True "Ogłoszenie A zniknęło z publicznej listy" (-not (Test-OnList (Invoke-Api GET "/api/listings/").Json $listingA))
Test-Api "Szczegóły A bez tokenu" 404 GET "/api/listings/$listingA"
Test-True "Ogłoszenie A jest na liście ukrytych" (Test-OnList (Invoke-Api GET "/api/listings/hidden" -Token $admin).Json $listingA)
Test-Api "Ponowne przyjęcie"             409 POST "/api/reports/accept" @{ id = $igorReportA.id } -Token $admin
Test-Api "Zgłoszenie ukrytego ogłoszenia" 404 POST "/api/reports/create" @{ listingId = $listingA; reason = "SPAM" } -Token $admin
$juliaNow = Find-Report (Invoke-Api GET "/api/reports/" -Token $admin).Json $juliaReportA.id
Test-True "Zgłoszenie Julii do A nadal PENDING, z flagą ukrycia" ($juliaNow.status -eq "PENDING" -and $juliaNow.listingHidden -eq $true)
Test-Api "Admin odrzuca zgłoszenie Julii" 200 POST "/api/reports/reject" @{ id = $juliaReportA.id; adminNote = "Już ukryte" } -Token $admin

Section "7. Usunięcie autorki usuwa zgłoszenia jej ogłoszeń (CASCADE)"
$users = (Invoke-Api GET "/api/users" -Token $admin).Json
$hannaId = ($users | Where-Object email -eq $hannaEmail).id
Test-Api "Admin usuwa Hannę" 204 DELETE "/api/users/delete" @{ id = $hannaId } -Token $admin
$all = (Invoke-Api GET "/api/reports/" -Token $admin).Json
Test-True "Zgłoszeń do jej ogłoszeń już nie ma" (-not (Test-OnList $all $igorReportA.id) -and -not (Test-OnList $all $juliaReportA.id) -and -not (Test-OnList $all $igorReportB.id))

Section "8. Sprzątanie"
foreach ($email in @($igorEmail, $juliaEmail)) {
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
