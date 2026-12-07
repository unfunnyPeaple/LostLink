<#
.SYNOPSIS
    Wypełnia bazę przykładowymi danymi do ręcznego testowania frontendu (zwłaszcza panelu admina).

.DESCRIPTION
    Wszystko idzie przez API, więc dane przechodzą normalną walidację.
    Tworzy:
      - 10 użytkowników (hasło dla wszystkich: Haslo12345678), w tym 1 zablokowany,
      - 1 dodatkową kategorię (Rowery i hulajnogi),
      - ok. 30 ogłoszeń w Krakowie (zgubione/znalezione, różne kategorie, statusy, część z punktem na mapie),
      - 12 zgłoszeń nadużyć: część oczekuje, część przyjęta (ogłoszenie ukryte), część odrzucona,
      - 1 ogłoszenie ukryte bezpośrednio przez admina.
    Dane admina czyta z pliku .env (ADMIN_EMAIL, ADMIN_PASSWORD).

    Najlepiej uruchomić raz na świeżej bazie. Drugie uruchomienie nie zduplikuje użytkowników
    ani kategorii, ale doda kolejne ogłoszenia.

.EXAMPLE
    powershell -ExecutionPolicy Bypass -File tests\seed-data.ps1
#>
param(
    [string]$BaseUrl = "http://localhost:8080",
    [string]$EnvFile = (Join-Path $PSScriptRoot "..\.env")
)

$ErrorActionPreference = "Stop"
$script:errors = 0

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

# Wysyła żądanie i zwraca { Status, Json }.
function Invoke-Api {
    param([string]$Method, [string]$Path, $Body = $null, [string]$Token = $null)

    $responseFile = New-TemporaryFile
    $requestFile = $null
    $curlArgs = @("-s", "-o", $responseFile.FullName, "-w", "%{http_code}", "-X", $Method, "$BaseUrl$Path")

    if ($Token) {
        $curlArgs += @("-H", "Authorization: Bearer $Token")
    }
    if ($null -ne $Body) {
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
        return [pscustomobject]@{ Status = $status; Json = $json; Text = $text }
    }
    finally {
        Remove-Item $responseFile.FullName
        if ($requestFile) { Remove-Item $requestFile.FullName }
    }
}

# Jak Invoke-Api, ale przy nieoczekiwanym kodzie wypisuje ostrzeżenie (skrypt jedzie dalej).
function Send([string]$What, [int[]]$Ok, [string]$Method, [string]$Path, $Body = $null, [string]$Token = $null) {
    $response = Invoke-Api -Method $Method -Path $Path -Body $Body -Token $Token
    if ($Ok -notcontains $response.Status) {
        $script:errors++
        Write-Host "  [!] $What - kod $($response.Status): $($response.Text)" -ForegroundColor Yellow
    }
    return $response
}

function Step([string]$Title) {
    Write-Host "`n== $Title ==" -ForegroundColor Cyan
}

# Data w przeszłości: $DaysAgo dni temu o losowej godzinie (format ISO, UTC)
function Past-Date([int]$DaysAgo) {
    $date = (Get-Date).Date.AddDays(-$DaysAgo).AddHours((Get-Random -Minimum 7 -Maximum 22)).AddMinutes((Get-Random -Minimum 0 -Maximum 59))
    if ($date -gt (Get-Date)) { $date = (Get-Date).AddHours(-1) }
    return $date.ToUniversalTime().ToString("yyyy-MM-ddTHH:mm:ssZ")
}

# ---------------------------------------------------------------------------
# Dane
# ---------------------------------------------------------------------------

Get-Random -SetSeed 2026 | Out-Null   # za każdym razem te same "losowe" wybory

$envValues = Read-EnvFile $EnvFile
$adminEmail = $envValues["ADMIN_EMAIL"]
$adminPassword = $envValues["ADMIN_PASSWORD"]
if (-not $adminEmail -or -not $adminPassword) { throw "Brak ADMIN_EMAIL lub ADMIN_PASSWORD w .env" }

$password = "Haslo12345678"

$people = @(
    @{ name = "Ewa M.";     email = "ewa.m@example.com" },
    @{ name = "Tomek R.";   email = "tomek.r@example.com" },
    @{ name = "Ola W.";     email = "ola.w@example.com" },
    @{ name = "Piotr S.";   email = "piotr.s@example.com" },
    @{ name = "Kasia N.";   email = "kasia.n@example.com" },
    @{ name = "Marek Z.";   email = "marek.z@example.com" },
    @{ name = "Ania K.";    email = "ania.k@example.com" },
    @{ name = "Bartek L.";  email = "bartek.l@example.com" },
    @{ name = "Magda P.";   email = "magda.p@example.com" },
    @{ name = "konto_nowe"; email = "konto.nowe@example.com" }
)

$places = @(
    @{ name = "Rynek Główny, przy Sukiennicach";     lat = 50.0617; lon = 19.9373 },
    @{ name = "Bulwar Podolski, Podgórze";           lat = 50.0478; lon = 19.9496 },
    @{ name = "Dworzec Główny, hala";                lat = 50.0675; lon = 19.9450 },
    @{ name = "Tramwaj 52, Rondo Mogilskie";         lat = 50.0669; lon = 19.9592 },
    @{ name = "Kazimierz, ul. Szeroka";              lat = 50.0516; lon = 19.9465 },
    @{ name = "Politechnika, ul. Warszawska 24";     lat = 50.0710; lon = 19.9430 },
    @{ name = "Park Jordana, przy stawie";           lat = 50.0610; lon = 19.9170 },
    @{ name = "Galeria Krakowska, parter";           lat = 50.0670; lon = 19.9470 },
    @{ name = "Błonia, od strony Alei 3 Maja";       lat = 50.0590; lon = 19.9130 },
    @{ name = "Nowa Huta, Plac Centralny";           lat = 50.0720; lon = 20.0370 },
    @{ name = "Wawel, dziedziniec";                  lat = 50.0540; lon = 19.9354 },
    @{ name = "AGH, ul. Czarnowiejska";              lat = 50.0660; lon = 19.9180 },
    @{ name = "Kładka Bernatka";                     lat = 50.0490; lon = 19.9480 },
    @{ name = "Plac Nowy, Kazimierz";                lat = 50.0517; lon = 19.9447 },
    @{ name = "Autobus 179, przystanek Balice";      lat = 50.0777; lon = 19.7848 }
)

$listingTemplates = @(
    @{ type = "FOUND"; category = "BAGS";        title = "Szary plecak z zeszytami";            description = "Plecak leżał na ławce, nikogo w pobliżu nie było. W środku są zeszyty i piórnik. Właściciel opisze resztę przy odbiorze." },
    @{ type = "LOST";  category = "WALLETS";     title = "Brązowy portfel skórzany";            description = "Zgubiłem portfel w drodze z uczelni. W środku dowód, karta miejska i zdjęcie psa. Proszę o kontakt, czeka nagroda." },
    @{ type = "FOUND"; category = "DOCUMENTS";   title = "Znaleziony dowód osobisty";           description = "Dowód osobisty leżał przy biletomacie. Oddam właścicielowi po potwierdzeniu danych." },
    @{ type = "LOST";  category = "ELECTRONICS"; title = "Słuchawki bezprzewodowe w białym etui"; description = "Zostawiłem słuchawki w tramwaju albo na przystanku. Etui ma naklejkę z kotem." },
    @{ type = "LOST";  category = "ANIMALS";     title = "Zaginął rudy kot - wabi się Imbir";   description = "Kot wymknął się z mieszkania, jest płochliwy. Ma białą łatkę na piersi i niebieską obrożę." },
    @{ type = "FOUND"; category = "CLOTHES";     title = "Granatowa kurtka zimowa";             description = "Kurtka wisiała na oparciu ławki przez cały dzień. Rozmiar M, w kieszeni rękawiczki." },
    @{ type = "LOST";  category = "KEYS";        title = "Pęk kluczy z pilotem do bramy";       description = "Trzy klucze i czarny pilot na zielonym breloku. Zgubione prawdopodobnie w czasie spaceru." },
    @{ type = "FOUND"; category = "ELECTRONICS"; title = "Telefon w czarnym etui";              description = "Znalazłam telefon na siedzeniu. Jest wyładowany, oddam po podaniu tapety lub kodu IMEI." },
    @{ type = "LOST";  category = "DOCUMENTS";   title = "Legitymacja studencka PK";            description = "Zgubiona legitymacja Politechniki Krakowskiej, wydział WIEiK. Bez niej nie wejdę na egzamin." },
    @{ type = "FOUND"; category = "WALLETS";     title = "Portfel z kartą miejską";             description = "Mały czarny portfel z kartą miejską i paragonami. Leżał przy wejściu." },
    @{ type = "LOST";  category = "BAGS";        title = "Czarna torba na laptopa";             description = "Torba z laptopem i ładowarką, na pasku przypinka z logo uczelni. Bardzo proszę o pomoc." },
    @{ type = "FOUND"; category = "ANIMALS";     title = "Znaleziony pies - beagle bez obroży"; description = "Spokojny, przyjazny pies błąkał się w parku. Jest u mnie, czeka na właściciela." },
    @{ type = "LOST";  category = "CLOTHES";     title = "Czerwony szalik w kratę";             description = "Szalik ma dla mnie wartość sentymentalną, prezent od babci. Zgubiony wieczorem." },
    @{ type = "FOUND"; category = "OTHER";       title = "Parasol w kropki";                    description = "Granatowy parasol w białe kropki, zostawiony przy wyjściu." },
    @{ type = "LOST";  category = "OTHER";       title = "Okulary korekcyjne w niebieskim etui"; description = "Okulary w cienkich, czarnych oprawkach. Etui z napisem optyka z Podgórza." },
    @{ type = "LOST";  category = "ELECTRONICS"; title = "Czytnik e-booków w skórzanym etui";   description = "Czytnik z pękniętym rogiem obudowy. Na pierwszej stronie zakładka z moim imieniem." },
    @{ type = "FOUND"; category = "KEYS";        title = "Klucz do roweru z zawieszką";         description = "Mały klucz do zapięcia rowerowego z żółtą zawieszką w kształcie gwiazdy." },
    @{ type = "LOST";  category = "ANIMALS";     title = "Zaginęła papużka falista";            description = "Zielono-żółta papużka wyleciała przez okno. Reaguje na imię Kiwi." },
    @{ type = "FOUND"; category = "DOCUMENTS";   title = "Prawo jazdy na nazwisko Nowak";       description = "Prawo jazdy leżało na chodniku. Oddam po potwierdzeniu imienia i daty urodzenia." },
    @{ type = "LOST";  category = "WALLETS";     title = "Etui na karty z legitymacją";         description = "Cienkie etui na karty, w środku legitymacja i karta do siłowni." },
    @{ type = "FOUND"; category = "BAGS";        title = "Worek z rzeczami na basen";           description = "Niebieski worek z ręcznikiem, czepkiem i klapkami." },
    @{ type = "FOUND"; category = "ELECTRONICS"; title = "Powerbank z kablem USB-C";            description = "Biały powerbank z podpiętym kablem, zostawiony przy gniazdku." },
    @{ type = "LOST";  category = "CLOTHES";     title = "Czapka z pomponem";                   description = "Szara wełniana czapka z dużym pomponem. Zgubiona w okolicy przystanku." },
    @{ type = "FOUND"; category = "OTHER";       title = "Książka z notatkami na marginesach";  description = "Lektura z mnóstwem notatek ołówkiem, na pierwszej stronie podpis Ania." },
    @{ type = "LOST";  category = "KEYS";        title = "Klucze do mieszkania z breloczkiem Wawel"; description = "Dwa klucze na breloku z miniaturą smoka wawelskiego." },
    @{ type = "FOUND"; category = "CLOTHES";     title = "Rękawiczki skórzane, damskie";        description = "Para brązowych rękawiczek leżała na schodach." },
    @{ type = "LOST";  category = "DOCUMENTS";   title = "Paszport w czerwonej okładce";        description = "Paszport zgubiony w drodze na lotnisko. Pilne, wylot za tydzień." },
    @{ type = "FOUND"; category = "WALLETS";     title = "Saszetka z drobnymi";                 description = "Mała saszetka z monetami i biletem miesięcznym." }
)

$bikeTemplates = @(
    @{ type = "LOST";  category = "BIKES"; title = "Skradziony rower miejski, zielony"; description = "Rower przypięty pod blokiem zniknął w nocy. Koszyk z przodu, dzwonek w kształcie biedronki." },
    @{ type = "FOUND"; category = "BIKES"; title = "Porzucona hulajnoga elektryczna";   description = "Hulajnoga stoi od kilku dni w krzakach przy bulwarach. Bez oznaczeń wypożyczalni." }
)

# ---------------------------------------------------------------------------
# Start
# ---------------------------------------------------------------------------

Write-Host "Generowanie danych: $BaseUrl" -ForegroundColor White
$health = Invoke-Api GET "/api/health"
if ($health.Status -ne 200) { throw "Aplikacja nie odpowiada pod $BaseUrl" }

$admin = (Send "Logowanie admina" @(200) POST "/api/auth/login" @{ email = $adminEmail; password = $adminPassword }).Json.token
if (-not $admin) { throw "Nie udało się zalogować jako admin" }

Step "1. Użytkownicy"
$tokens = @{}
foreach ($person in $people) {
    $register = Send "Rejestracja $($person.email)" @(201, 409) POST "/api/auth/register" @{ email = $person.email; password = $password; displayName = $person.name }
    $login = Send "Logowanie $($person.email)" @(200) POST "/api/auth/login" @{ email = $person.email; password = $password }
    $tokens[$person.email] = $login.Json.token
    $state = if ($register.Status -eq 409) { "już był" } else { "nowy" }
    Write-Host ("  {0,-12} {1,-26} ({2})" -f $person.name, $person.email, $state)
}
$emails = @($people | ForEach-Object { $_.email })

Step "2. Kategoria dodatkowa"
$category = Send "Kategoria BIKES" @(201, 409) POST "/api/categories/create" @{ code = "BIKES"; name = "Rowery i hulajnogi" } -Token $admin
Write-Host "  BIKES - Rowery i hulajnogi ($(if ($category.Status -eq 409) { 'już była' } else { 'nowa' }))"

Step "3. Ogłoszenia"
$created = @()   # { id, title, authorEmail }
$allTemplates = $listingTemplates + $bikeTemplates
for ($i = 0; $i -lt $allTemplates.Count; $i++) {
    $template = $allTemplates[$i]
    $authorEmail = $emails[$i % $emails.Count]
    $place = $places | Get-Random
    $body = @{
        type        = $template.type
        category    = $template.category
        title       = $template.title
        location    = $place.name
        date        = Past-Date (Get-Random -Minimum 0 -Maximum 45)
        description = $template.description
        contact     = "Napisz SMS: 600 $(Get-Random -Minimum 100 -Maximum 999) $(Get-Random -Minimum 100 -Maximum 999) albo e-mail $authorEmail"
    }
    if ($i % 3 -ne 2) {
        # 2 na 3 ogłoszenia mają punkt na mapie (z małym przesunięciem, żeby pinezki się nie nakładały)
        $body.latitude = [math]::Round($place.lat + (Get-Random -Minimum -20 -Maximum 20) / 10000, 5)
        $body.longitude = [math]::Round($place.lon + (Get-Random -Minimum -20 -Maximum 20) / 10000, 5)
    }

    $response = Send "Ogłoszenie '$($template.title)'" @(200) POST "/api/listings/add" $body -Token $tokens[$authorEmail]
    if ($response.Json.id) {
        $created += [pscustomobject]@{ id = $response.Json.id; title = $template.title; authorEmail = $authorEmail }

        # Część ogłoszeń dostaje inny status niż ACTIVE
        if ($i % 6 -eq 4) {
            Send "Status PICKUP" @(200) PUT "/api/listings/update" @{ id = $response.Json.id; status = "PICKUP" } -Token $tokens[$authorEmail] | Out-Null
        }
        elseif ($i % 7 -eq 5) {
            Send "Status RETURNED" @(200) PUT "/api/listings/update" @{ id = $response.Json.id; status = "RETURNED" } -Token $tokens[$authorEmail] | Out-Null
        }
    }
}
Write-Host "  Dodano ogłoszeń: $($created.Count)"

Step "4. Zgłoszenia nadużyć"
$reportPlan = @(
    @{ reason = "FAKE";          comment = $null;                                            resolve = "pending" },
    @{ reason = "PERSONAL_DATA"; comment = "Na zdjęciu widać numer dowodu";                  resolve = "pending" },
    @{ reason = "SPAM";          comment = "To samo ogłoszenie wrzucone kilka razy";         resolve = "pending" },
    @{ reason = "OFFENSIVE";     comment = "Obraźliwy opis";                                 resolve = "pending" },
    @{ reason = "OTHER";         comment = "Wygląda na próbę wyłudzenia pieniędzy za zwrot"; resolve = "pending" },
    @{ reason = "FAKE";          comment = "Ten sam telefon w kilku ogłoszeniach";            resolve = "pending" },
    @{ reason = "SPAM";          comment = $null;                                            resolve = "pending" },
    @{ reason = "PERSONAL_DATA"; comment = "Pełne imię, nazwisko i adres w opisie";           resolve = "accept" },
    @{ reason = "OFFENSIVE";     comment = "Wulgaryzmy w tytule";                             resolve = "accept" },
    @{ reason = "SPAM";          comment = "Reklama sklepu";                                  resolve = "reject" },
    @{ reason = "FAKE";          comment = $null;                                            resolve = "reject" },
    @{ reason = "OTHER";         comment = "Nie jestem pewien, proszę sprawdzić";             resolve = "reject" }
)
$counts = @{ pending = 0; accept = 0; reject = 0 }
for ($i = 0; $i -lt $reportPlan.Count; $i++) {
    $plan = $reportPlan[$i]
    $listing = $created[($i * 2 + 1) % $created.Count]
    # Zgłasza ktoś inny niż autor
    $reporterEmail = $emails | Where-Object { $_ -ne $listing.authorEmail } | Get-Random
    $body = @{ listingId = $listing.id; reason = $plan.reason }
    if ($plan.comment) { $body.comment = $plan.comment }

    $report = Send "Zgłoszenie '$($listing.title)'" @(201, 409) POST "/api/reports/create" $body -Token $tokens[$reporterEmail]
    if ($report.Status -ne 201) { continue }

    switch ($plan.resolve) {
        "accept" { Send "Przyjęcie zgłoszenia" @(200) POST "/api/reports/accept" @{ id = $report.Json.id; adminNote = "Narusza regulamin" } -Token $admin | Out-Null }
        "reject" { Send "Odrzucenie zgłoszenia" @(200) POST "/api/reports/reject" @{ id = $report.Json.id; adminNote = "Brak naruszenia" } -Token $admin | Out-Null }
    }
    $counts[$plan.resolve]++
}
Write-Host "  Oczekujące: $($counts.pending), przyjęte (ogłoszenie ukryte): $($counts.accept), odrzucone: $($counts.reject)"

Step "5. Moderacja i blokada"
$toHide = $created | Where-Object { $_.authorEmail -eq "konto.nowe@example.com" } | Select-Object -Last 1
if ($toHide) {
    Send "Ukrycie ogłoszenia" @(200) POST "/api/listings/hide" @{ id = $toHide.id; hidden = $true } -Token $admin | Out-Null
    Write-Host "  Ukryte przez admina: '$($toHide.title)'"
}
$users = (Send "Lista użytkowników" @(200) GET "/api/users" -Token $admin).Json
$blocked = $users | Where-Object email -eq "marek.z@example.com"
if ($blocked) {
    Send "Blokada Marka" @(200) POST "/api/users/block" @{ id = $blocked.id; blocked = $true } -Token $admin | Out-Null
    Write-Host "  Zablokowany: Marek Z. (marek.z@example.com)"
}

# ---------------------------------------------------------------------------
# Podsumowanie
# ---------------------------------------------------------------------------

Write-Host ""
if ($script:errors -eq 0) {
    Write-Host "Gotowe. Hasło wszystkich użytkowników testowych: $password" -ForegroundColor Green
}
else {
    Write-Host "Gotowe, ale z ostrzeżeniami: $script:errors (szczegóły wyżej). Hasło użytkowników: $password" -ForegroundColor Yellow
}
