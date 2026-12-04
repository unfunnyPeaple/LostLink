<#
.SYNOPSIS
    Testy modułu ogłoszeń: dodawanie, walidacja, edycja, szczegóły, /my i usuwanie.

.DESCRIPTION
    Wysyła żądania do działającej aplikacji i sprawdza kody odpowiedzi.
    Dane admina czyta z pliku .env (ADMIN_EMAIL, ADMIN_PASSWORD) - admin jest potrzebny tylko do sprzątania.
    Tworzy dwóch użytkowników testowych (Daria i Emil) i na końcu ich usuwa (razem z ogłoszeniami).

.EXAMPLE
    powershell -ExecutionPolicy Bypass -File tests\listing-test.ps1

.EXAMPLE
    powershell -ExecutionPolicy Bypass -File tests\listing-test.ps1 -BaseUrl http://localhost:9090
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
$dariaEmail = "daria$suffix@test.pl"
$emilEmail = "emil$suffix@test.pl"
$password = "TestoweHaslo123"

$yesterday = (Get-Date).ToUniversalTime().AddDays(-1).ToString("yyyy-MM-ddTHH:mm:ssZ")
$inTwoDays = (Get-Date).ToUniversalTime().AddDays(2).ToString("yyyy-MM-ddTHH:mm:ssZ")

# Poprawne ogłoszenie; w testach walidacji psujemy w nim jedno pole
function New-Listing([hashtable]$Changes = @{}) {
    $listing = @{
        type        = "LOST"
        category    = "WALLETS"
        title       = "Czarny portfel"
        location    = "Kraków, Rynek"
        date        = $yesterday
        description = "Skórzany portfel z dokumentami"
        contact     = "123 456 789"
    }
    foreach ($key in $Changes.Keys) {
        if ($null -eq $Changes[$key]) { $listing.Remove($key) } else { $listing[$key] = $Changes[$key] }
    }
    return $listing
}

$pngFile = New-TemporaryFile
[IO.File]::WriteAllBytes($pngFile.FullName, [Convert]::FromBase64String(
    "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg=="))

Write-Host "Testy ogłoszeń: $BaseUrl (Daria: $dariaEmail, Emil: $emilEmail)" -ForegroundColor White

# ---------------------------------------------------------------------------
# Testy
# ---------------------------------------------------------------------------

Section "1. Przygotowanie"
$health = Test-Api "Health" 200 GET "/api/health" -PassThru
Require ($health.Status -eq 200) "działającej aplikacji pod $BaseUrl"
Test-Api "Rejestracja Darii" 201 POST "/api/auth/register" @{ email = $dariaEmail; password = $password; displayName = "Daria" }
Test-Api "Rejestracja Emila" 201 POST "/api/auth/register" @{ email = $emilEmail;  password = $password; displayName = "Emil" }
$admin = (Test-Api "Logowanie admina" 200 POST "/api/auth/login" @{ email = $adminEmail; password = $adminPassword } -PassThru).Json.token
$daria = (Test-Api "Logowanie Darii"  200 POST "/api/auth/login" @{ email = $dariaEmail; password = $password }      -PassThru).Json.token
$emil  = (Test-Api "Logowanie Emila"  200 POST "/api/auth/login" @{ email = $emilEmail;  password = $password }      -PassThru).Json.token
Require $admin "tokenu admina"
Require $daria "tokenu Darii"
Require $emil "tokenu Emila"

Section "2. Dodawanie"
Test-Api "Dodanie bez tokenu" 401 POST "/api/listings/add" (New-Listing)
$listing = (Test-Api "Poprawne ogłoszenie" 200 POST "/api/listings/add" (New-Listing) -Token $daria -PassThru).Json
Require $listing.id "id ogłoszenia"
$listingId = $listing.id
Test-True "Nowe ogłoszenie ma status ACTIVE" ($listing.status -eq "ACTIVE")
Test-True "Białe znaki w tytule obcięte" ((Invoke-Api POST "/api/listings/add" (New-Listing @{ title = "  Klucze  " }) -Token $daria).Json.title -eq "Klucze")
$point = (Test-Api "Ogłoszenie z punktem na mapie" 200 POST "/api/listings/add" (New-Listing @{ latitude = 50.06; longitude = 19.94 }) -Token $daria -PassThru).Json
Test-True "Współrzędne zapisane" ($point.latitude -eq 50.06 -and $point.longitude -eq 19.94)

Section "3. Walidacja przy dodawaniu (400)"
Test-Api "Brak typu"                 400 POST "/api/listings/add" (New-Listing @{ type = $null })                -Token $daria
Test-Api "Nieznany typ"              400 POST "/api/listings/add" (New-Listing @{ type = "STOLEN" })             -Token $daria
Test-Api "Brak kategorii"            400 POST "/api/listings/add" (New-Listing @{ category = $null })            -Token $daria
Test-Api "Brak tytułu"               400 POST "/api/listings/add" (New-Listing @{ title = $null })               -Token $daria
Test-Api "Tytuł z samych spacji"     400 POST "/api/listings/add" (New-Listing @{ title = "   " })               -Token $daria
Test-Api "Za długi tytuł (121)"      400 POST "/api/listings/add" (New-Listing @{ title = ("x" * 121) })         -Token $daria
Test-Api "Za długie miejsce (201)"   400 POST "/api/listings/add" (New-Listing @{ location = ("x" * 201) })      -Token $daria
Test-Api "Za długi opis (2001)"      400 POST "/api/listings/add" (New-Listing @{ description = ("x" * 2001) })  -Token $daria
Test-Api "Brak kontaktu"             400 POST "/api/listings/add" (New-Listing @{ contact = $null })             -Token $daria
Test-Api "Za długi kontakt (301)"    400 POST "/api/listings/add" (New-Listing @{ contact = ("x" * 301) })       -Token $daria
Test-Api "Brak daty"                 400 POST "/api/listings/add" (New-Listing @{ date = $null })                -Token $daria
Test-Api "Data w złym formacie"      400 POST "/api/listings/add" (New-Listing @{ date = "wczoraj" })            -Token $daria
Test-Api "Data z przyszłości"        400 POST "/api/listings/add" (New-Listing @{ date = $inTwoDays })           -Token $daria
Test-Api "Tylko szerokość"           400 POST "/api/listings/add" (New-Listing @{ latitude = 50.06 })            -Token $daria
Test-Api "Szerokość poza zakresem"   400 POST "/api/listings/add" (New-Listing @{ latitude = 91; longitude = 19 }) -Token $daria
Test-Api "Długość poza zakresem"     400 POST "/api/listings/add" (New-Listing @{ latitude = 50; longitude = 181 }) -Token $daria
Test-Api "Obcy adres zdjęcia"        400 POST "/api/listings/add" (New-Listing @{ photo = "https://example.com/a.jpg" }) -Token $daria
Test-Api "Nieznane pole w JSON"      400 POST "/api/listings/add" (New-Listing @{ cena = 100 })                  -Token $daria

Section "4. Zdjęcie w ogłoszeniu"
$photoUrl = (Test-Api "Wrzucenie zdjęcia" 201 POST "/api/photos/" -Token $daria -File $pngFile.FullName -ContentType "image/png" -PassThru).Json.url
Require $photoUrl "adresu zdjęcia"
$withPhoto = (Test-Api "Ogłoszenie ze zdjęciem" 200 POST "/api/listings/add" (New-Listing @{ photo = $photoUrl }) -Token $daria -PassThru).Json
Test-True "Adres zdjęcia zapisany" ($withPhoto.photo -eq $photoUrl)
Test-Api "Zdjęcie da się pobrać"         200 GET "$photoUrl"
Test-Api "Usunięcie zdjęcia (pusty tekst)" 200 PUT "/api/listings/update" @{ id = $withPhoto.id; photo = "" } -Token $daria
Test-True "Ogłoszenie bez zdjęcia" ($null -eq (Invoke-Api GET "/api/listings/$($withPhoto.id)").Json.photo)

Section "5. Edycja"
$edited = (Test-Api "Zmiana tytułu" 200 PUT "/api/listings/update" @{ id = $listingId; title = "Brązowy portfel" } -Token $daria -PassThru).Json
Test-True "Tytuł zmieniony, opis bez zmian" ($edited.title -eq "Brązowy portfel" -and $edited.description -eq "Skórzany portfel z dokumentami")
Test-Api "Status PICKUP"            200 PUT "/api/listings/update" @{ id = $listingId; status = "PICKUP" }   -Token $daria
Test-Api "Status RETURNED"          200 PUT "/api/listings/update" @{ id = $listingId; status = "RETURNED" } -Token $daria
Test-True "Status zapisany" ((Invoke-Api GET "/api/listings/$listingId").Json.status -eq "RETURNED")
Test-Api "Nieznany status"          400 PUT "/api/listings/update" @{ id = $listingId; status = "LOST_FOREVER" } -Token $daria
Test-Api "Pusty tytuł"              400 PUT "/api/listings/update" @{ id = $listingId; title = "" }          -Token $daria
Test-Api "Data z przyszłości"       400 PUT "/api/listings/update" @{ id = $listingId; date = $inTwoDays }   -Token $daria
Test-Api "Same id, nic do zmiany"   400 PUT "/api/listings/update" @{ id = $listingId }                      -Token $daria
Test-Api "Brak id"                  400 PUT "/api/listings/update" @{ title = "X" }                          -Token $daria
Test-Api "Nieistniejące ogłoszenie" 404 PUT "/api/listings/update" @{ id = [guid]::NewGuid().ToString(); title = "X" } -Token $daria
Test-Api "Edycja bez tokenu"        401 PUT "/api/listings/update" @{ id = $listingId; title = "X" }
Test-Api "Edycja cudzego (Emil)"    403 PUT "/api/listings/update" @{ id = $listingId; title = "X" }         -Token $emil

Section "6. Punkt na mapie przy edycji"
Test-Api "Dodanie punktu"                  200 PUT "/api/listings/update" @{ id = $listingId; latitude = 50.0; longitude = 20.0 } -Token $daria
Test-Api "Zmiana tylko jednej współrzędnej" 400 PUT "/api/listings/update" @{ id = $listingId; latitude = 51.0 }               -Token $daria
Test-Api "Ustawienie i usunięcie naraz"    400 PUT "/api/listings/update" @{ id = $listingId; latitude = 1; longitude = 1; removeLocation = $true } -Token $daria
Test-Api "Usunięcie punktu"                200 PUT "/api/listings/update" @{ id = $listingId; removeLocation = $true }        -Token $daria
$details = (Invoke-Api GET "/api/listings/$listingId").Json
Test-True "Punkt usunięty" ($null -eq $details.latitude -and $null -eq $details.longitude)

Section "7. Lista i szczegóły"
$all = (Test-Api "Publiczna lista bez tokenu" 200 GET "/api/listings/" -PassThru).Json
$onList = $all | Where-Object id -eq $listingId
Test-True "Ogłoszenie jest na liście" ([bool]$onList)
Test-True "Lista nie pokazuje kontaktu" (-not ($onList.PSObject.Properties.Name -contains "contact"))
Test-True "Lista pokazuje autora" ($onList.displayName -eq "Daria")

$anon = (Test-Api "Szczegóły bez tokenu" 200 GET "/api/listings/$listingId" -PassThru).Json
Test-True "Anonim nie widzi kontaktu" ($null -eq $anon.contact)
Test-True "Anonim: mine = false" ($anon.mine -eq $false)
$own = (Test-Api "Szczegóły jako autorka" 200 GET "/api/listings/$listingId" -Token $daria -PassThru).Json
Test-True "Autorka widzi kontakt i mine = true" ($own.contact -eq "123 456 789" -and $own.mine -eq $true)
Test-True "Szczegóły mają autora" ($own.authorName -eq "Daria")
$other = (Test-Api "Szczegóły jako Emil" 200 GET "/api/listings/$listingId" -Token $emil -PassThru).Json
Test-True "Emil widzi kontakt, mine = false" ($other.contact -eq "123 456 789" -and $other.mine -eq $false)
Test-Api "Nieistniejące ogłoszenie"         404 GET "/api/listings/$([guid]::NewGuid())"
Test-Api "Zły identyfikator w adresie"      404 GET "/api/listings/to-nie-jest-uuid"
Test-Api "36 myślników zamiast UUID"        404 GET "/api/listings/$('-' * 36)"

Section "8. Moje ogłoszenia (/my)"
Test-Api "Ogłoszenie Emila" 200 POST "/api/listings/add" (New-Listing @{ title = "Parasol Emila" }) -Token $emil
Test-Api "/my bez tokenu" 401 GET "/api/listings/my"
$dariaIds = @((Test-Api "/my Darii" 200 GET "/api/listings/my" -Token $daria -PassThru).Json | ForEach-Object { $_.id })
$emilIds  = @((Test-Api "/my Emila" 200 GET "/api/listings/my" -Token $emil  -PassThru).Json | ForEach-Object { $_.id })
Test-True "Daria ma swoje 4 ogłoszenia" ($dariaIds.Count -eq 4 -and $dariaIds -contains $listingId)
Test-True "Emil ma tylko swoje 1 ogłoszenie" ($emilIds.Count -eq 1 -and -not ($emilIds -contains $listingId))
$adminUsers = (Test-Api "Lista użytkowników (admin)" 200 GET "/api/users" -Token $admin -PassThru).Json
Test-True "Lista użytkowników: Daria ma 4 ogłoszenia" ((($adminUsers | Where-Object email -eq $dariaEmail).listingCount) -eq 4)
Test-True "Lista użytkowników: Emil ma 1 ogłoszenie"  ((($adminUsers | Where-Object email -eq $emilEmail).listingCount) -eq 1)

Section "9. Usuwanie"
Test-Api "Usunięcie bez tokenu"     401 DELETE "/api/listings/delete" @{ id = $listingId }
Test-Api "Usunięcie cudzego (Emil)" 403 DELETE "/api/listings/delete" @{ id = $listingId } -Token $emil
Test-Api "Brak id"                  400 DELETE "/api/listings/delete" @{}                  -Token $daria
Test-Api "Usunięcie własnego"       200 DELETE "/api/listings/delete" @{ id = $listingId } -Token $daria
Test-Api "Szczegóły usuniętego"     404 GET    "/api/listings/$listingId"
Test-Api "Ponowne usunięcie"        404 DELETE "/api/listings/delete" @{ id = $listingId } -Token $daria

Section "10. Sprzątanie"
$users = (Invoke-Api GET "/api/users" -Token $admin).Json
foreach ($email in @($dariaEmail, $emilEmail)) {
    $id = ($users | Where-Object email -eq $email).id
    Test-Api "Usunięcie $email (z ogłoszeniami)" 204 DELETE "/api/users/delete" @{ id = $id } -Token $admin
}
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
