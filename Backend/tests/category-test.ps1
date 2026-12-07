<#
.SYNOPSIS
    Testy modułu kategorii: lista, dodawanie, zmiana nazwy i usuwanie (admin).

.DESCRIPTION
    Wysyła żądania do działającej aplikacji i sprawdza kody odpowiedzi.
    Dane admina czyta z pliku .env (ADMIN_EMAIL, ADMIN_PASSWORD).
    Tworzy użytkownika testowego i kategorię testową, na końcu je usuwa.

.EXAMPLE
    powershell -ExecutionPolicy Bypass -File tests\category-test.ps1

.EXAMPLE
    powershell -ExecutionPolicy Bypass -File tests\category-test.ps1 -BaseUrl http://localhost:9090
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
$userEmail = "cezary$suffix@test.pl"
$password = "TestoweHaslo123"

# Kod kategorii może mieć tylko litery i _, więc losujemy 6 liter
$letters = -join ((65..90) | Get-Random -Count 6 | ForEach-Object { [char]$_ })
$code = "TEST_$letters"
$name = "Testowa $letters"
$yesterday = (Get-Date).ToUniversalTime().AddDays(-1).ToString("yyyy-MM-ddTHH:mm:ssZ")

Write-Host "Testy kategorii: $BaseUrl (kategoria: $code, użytkownik: $userEmail)" -ForegroundColor White

# ---------------------------------------------------------------------------
# Testy
# ---------------------------------------------------------------------------

Section "1. Przygotowanie"
$health = Test-Api "Health" 200 GET "/api/health" -PassThru
Require ($health.Status -eq 200) "działającej aplikacji pod $BaseUrl"
Test-Api "Rejestracja użytkownika" 201 POST "/api/auth/register" @{ email = $userEmail; password = $password; displayName = "Cezary" }
$admin = (Test-Api "Logowanie admina"       200 POST "/api/auth/login" @{ email = $adminEmail; password = $adminPassword } -PassThru).Json.token
$user  = (Test-Api "Logowanie użytkownika"  200 POST "/api/auth/login" @{ email = $userEmail;  password = $password }      -PassThru).Json.token
Require $admin "tokenu admina"
Require $user "tokenu użytkownika"

Section "2. Publiczna lista"
$list = (Test-Api "Lista bez tokenu" 200 GET "/api/categories/" -PassThru).Json
Test-True "Na liście jest KEYS" ([bool]($list | Where-Object code -eq "KEYS"))
$keysName = ($list | Where-Object code -eq "KEYS").name

Section "3. Tylko admin zarządza"
Test-Api "Dodanie bez tokenu"       401 POST   "/api/categories/create" @{ code = $code; name = $name }
Test-Api "Dodanie jako user"        403 POST   "/api/categories/create" @{ code = $code; name = $name } -Token $user
Test-Api "Zmiana nazwy jako user"   403 POST   "/api/categories/rename" @{ code = "KEYS"; name = "X" } -Token $user
Test-Api "Usunięcie jako user"      403 DELETE "/api/categories/delete" @{ code = "KEYS" }             -Token $user

Section "4. Walidacja przy dodawaniu"
Test-Api "Brak pola code"           400 POST "/api/categories/create" @{ name = $name }                       -Token $admin
Test-Api "Brak pola name"           400 POST "/api/categories/create" @{ code = $code }                       -Token $admin
Test-Api "Za krótki kod"            400 POST "/api/categories/create" @{ code = "A"; name = $name }            -Token $admin
Test-Api "Kod z cyfrą i myślnikiem" 400 POST "/api/categories/create" @{ code = "BIKES-1"; name = $name }      -Token $admin
Test-Api "Pusta nazwa"              400 POST "/api/categories/create" @{ code = $code; name = "   " }          -Token $admin
Test-Api "Za długa nazwa (51)"      400 POST "/api/categories/create" @{ code = $code; name = ("x" * 51) }     -Token $admin

Section "5. Dodawanie"
$createdCategory = (Test-Api "Dodanie (kod małymi literami)" 201 POST "/api/categories/create" @{ code = $code.ToLower(); name = $name } -Token $admin -PassThru).Json
Test-True "Kod zapisany wielkimi literami" ($createdCategory.code -ceq $code)
Test-Api "Ten sam kod drugi raz"            409 POST "/api/categories/create" @{ code = $code; name = "Inna nazwa $letters" } -Token $admin
Test-Api "Ta sama nazwa (inna wielkość)"    409 POST "/api/categories/create" @{ code = "${code}_B"; name = $name.ToUpper() } -Token $admin
$list = (Invoke-Api GET "/api/categories/").Json
Test-True "Nowa kategoria jest na liście" ([bool]($list | Where-Object code -eq $code))

Section "6. Zmiana nazwy"
$newName = "Zmieniona $letters"
$renamed = (Test-Api "Zmiana nazwy"                 200 POST "/api/categories/rename" @{ code = $code; name = $newName } -Token $admin -PassThru).Json
Test-True "Zwrócona nowa nazwa" ($renamed.name -eq $newName)
Test-Api "Zmiana na tę samą nazwę"         200 POST "/api/categories/rename" @{ code = $code; name = $newName }  -Token $admin
Test-Api "Zmiana na nazwę innej kategorii" 409 POST "/api/categories/rename" @{ code = $code; name = $keysName } -Token $admin
Test-Api "Pusta nazwa"                     400 POST "/api/categories/rename" @{ code = $code; name = "" }        -Token $admin
Test-Api "Nieistniejąca kategoria"         404 POST "/api/categories/rename" @{ code = "NIE_MA_TAKIEJ"; name = "X $letters" } -Token $admin

Section "7. Ogłoszenia korzystają z kategorii z tabeli"
$listingBody = @{
    type = "FOUND"; category = $code.ToLower(); title = "Rower testowy"; location = "Kraków"
    date = $yesterday; description = "Test kategorii z tabeli"; contact = "123 456 789"
}
$newListing = (Test-Api "Ogłoszenie w nowej kategorii admina" 200 POST "/api/listings/add" $listingBody -Token $user -PassThru).Json
Test-True "Kategoria zapisana wielkimi literami" ($newListing.category -ceq $code)
$listingBody.category = "NIE_MA_TAKIEJ"
Test-Api "Ogłoszenie w nieznanej kategorii"   400 POST "/api/listings/add"    $listingBody -Token $user
Test-Api "Edycja na nieznaną kategorię"       400 PUT  "/api/listings/update" @{ id = $newListing.id; category = "NIE_MA_TAKIEJ" } -Token $user
Test-Api "Edycja na istniejącą kategorię"     200 PUT  "/api/listings/update" @{ id = $newListing.id; category = "OTHER" }        -Token $user
Test-Api "Edycja z powrotem na nową"          200 PUT  "/api/listings/update" @{ id = $newListing.id; category = $code }          -Token $user

Section "8. Usuwanie"
Test-Api "Ogłoszenie w kategorii KEYS" 200 POST "/api/listings/add" @{
    type = "FOUND"; category = "KEYS"; title = "Klucze testowe"; location = "Kraków"
    date = $yesterday; description = "Test kategorii"; contact = "123 456 789"
} -Token $user
Test-Api "Usunięcie używanej (KEYS)"   409 DELETE "/api/categories/delete" @{ code = "KEYS" }  -Token $admin
Test-Api "Usunięcie nowej, użytej"      409 DELETE "/api/categories/delete" @{ code = $code }   -Token $admin
Test-Api "Usunięcie ogłoszenia z nowej" 200 DELETE "/api/listings/delete" @{ id = $newListing.id } -Token $user
Test-Api "Usunięcie nowej kategorii"   204 DELETE "/api/categories/delete" @{ code = $code }   -Token $admin
Test-Api "Ponowne usunięcie"           404 DELETE "/api/categories/delete" @{ code = $code }   -Token $admin
$list = (Invoke-Api GET "/api/categories/").Json
Test-True "Kategorii nie ma na liście" (-not ($list | Where-Object code -eq $code))

Section "9. Sprzątanie"
$users = (Invoke-Api GET "/api/users" -Token $admin).Json
$userId = ($users | Where-Object email -eq $userEmail).id
Test-Api "Usunięcie użytkownika (razem z ogłoszeniem)" 204 DELETE "/api/users/delete" @{ id = $userId } -Token $admin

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
