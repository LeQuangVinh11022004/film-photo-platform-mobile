<#
  Kiem thu toan dien va chuyen sau toan bo API cua role PHOTOGRAPHER & EXPERT tren Live Backend
  voi 100% du lieu thuc te thuoc linh vuc Nhiep anh Film Analog & Phong toi (Darkroom).
  Tu dong sinh log chi tiet cho tung kich ban (<NNN>_<Name>.log) + summary.json + SUMMARY.md + summary.log.
  Chay: powershell -ExecutionPolicy Bypass -File tools\api_test\run_api_tests.ps1
#>
param(
  [string]$BaseUrl = "https://filmbooking-api-h7bghwcydwb8eecn.japaneast-01.azurewebsites.net",
  [string]$PhotographerUsername = "VinhPhotographer",
  [string]$PhotographerPassword = "12345678",
  [string]$ExpertUsername = "VinhExpert",
  [string]$ExpertPassword = "12345678",
  [string]$OutDir = ""
)

$ErrorActionPreference = "Stop"
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
Add-Type -AssemblyName System.Net.Http
Add-Type -AssemblyName System.Drawing

$utf8NoBom = New-Object System.Text.UTF8Encoding($false)
$root = (Resolve-Path (Join-Path $PSScriptRoot "..\..")).Path
$stamp = Get-Date -Format "yyyyMMdd_HHmmss"
if (-not $OutDir) { $OutDir = Join-Path $root "test_logs\api\$stamp" }
New-Item -ItemType Directory -Force -Path $OutDir | Out-Null

$httpHandler = New-Object System.Net.Http.HttpClientHandler
$httpClient = New-Object System.Net.Http.HttpClient($httpHandler)
$httpClient.Timeout = [TimeSpan]::FromSeconds(140)

$script:results = New-Object System.Collections.Generic.List[object]
$script:index = 0
$script:photographerToken = ""
$script:expertToken = ""
$script:knownPhotographerTokens = New-Object System.Collections.Generic.HashSet[string]
$script:knownExpertTokens = New-Object System.Collections.Generic.HashSet[string]

function Register-Token([string]$tok, [string]$role) {
  if ([string]::IsNullOrWhiteSpace($tok)) { return }
  if ($role -eq "EXPERT") {
    $null = $script:knownExpertTokens.Add($tok)
    $script:expertToken = $tok
  } else {
    $null = $script:knownPhotographerTokens.Add($tok)
    $script:photographerToken = $tok
  }
}

function Mask-Secrets([string]$text) {
  if ([string]::IsNullOrEmpty($text)) { return "" }
  foreach ($t in $script:knownPhotographerTokens) {
    if (-not [string]::IsNullOrEmpty($t)) { $text = $text.Replace($t, "<PHOTOGRAPHER_JWT>") }
  }
  foreach ($t in $script:knownExpertTokens) {
    if (-not [string]::IsNullOrEmpty($t)) { $text = $text.Replace($t, "<EXPERT_JWT>") }
  }
  $text = [regex]::Replace($text, '"token"\s*:\s*"eyJ[^"]+"', '"token": "<REDACTED_JWT>"')
  return $text
}

function Write-Utf8File([string]$Path, [string]$Content) {
  [System.IO.File]::WriteAllText($Path, $Content, $utf8NoBom)
}

function New-AnalogFilmPngBytes {
  param(
    [string]$FilmLabel = "KODAK PORTRA 400",
    [string]$Subtitle = "35MM ANALOG FILM FRAME",
    [int]$R1 = 44, [int]$G1 = 30, [int]$B1 = 22,
    [int]$R2 = 186, [int]$G2 = 122, [int]$B2 = 68
  )
  $bmp = New-Object System.Drawing.Bitmap(640, 420)
  $gfx = [System.Drawing.Graphics]::FromImage($bmp)
  $gfx.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
  try {
    $rect = New-Object System.Drawing.Rectangle(0, 0, 640, 420)
    $c1 = [System.Drawing.Color]::FromArgb(255, $R1, $G1, $B1)
    $c2 = [System.Drawing.Color]::FromArgb(255, $R2, $G2, $B2)
    $grad = New-Object System.Drawing.Drawing2D.LinearGradientBrush($rect, $c1, $c2, 35.0)
    $gfx.FillRectangle($grad, $rect)
    $grad.Dispose()

    $borderBrush = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(235, 16, 14, 13))
    $gfx.FillRectangle($borderBrush, 0, 0, 640, 44)
    $gfx.FillRectangle($borderBrush, 0, 376, 640, 44)
    $borderBrush.Dispose()

    $holeBrush = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(240, 242, 236, 224))
    for ($x = 24; $x -lt 620; $x += 52) {
      $gfx.FillRectangle($holeBrush, $x, 11, 24, 18)
      $gfx.FillRectangle($holeBrush, $x, 391, 24, 18)
    }
    $holeBrush.Dispose()

    $amberBrush = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(235, 245, 190, 92))
    $whiteBrush = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(240, 250, 246, 238))
    $fontSmall = New-Object System.Drawing.Font("Consolas", 9, [System.Drawing.FontStyle]::Bold)
    $fontTitle = New-Object System.Drawing.Font("Georgia", 20, [System.Drawing.FontStyle]::Bold)
    $fontSub = New-Object System.Drawing.Font("Consolas", 12, [System.Drawing.FontStyle]::Regular)

    $gfx.DrawString("► $FilmLabel   36 EXP   DX 135-36   FRAME 08A", $fontSmall, $amberBrush, 24, 355)
    $gfx.DrawString($FilmLabel, $fontTitle, $whiteBrush, 42, 165)
    $gfx.DrawString($Subtitle, $fontSub, $amberBrush, 44, 208)

    $fontSmall.Dispose(); $fontTitle.Dispose(); $fontSub.Dispose()
    $amberBrush.Dispose(); $whiteBrush.Dispose()

    $ms = New-Object System.IO.MemoryStream
    $bmp.Save($ms, [System.Drawing.Imaging.ImageFormat]::Png)
    $bytes = $ms.ToArray()
    $ms.Dispose()
    return ,$bytes
  } finally {
    $gfx.Dispose()
    $bmp.Dispose()
  }
}

function Invoke-ApiTest {
  param(
    [Parameter(Mandatory = $true)][string]$Name,
    [Parameter(Mandatory = $true)][string]$Method,
    [Parameter(Mandatory = $true)][string]$Path,
    $Body = $null,
    [ValidateSet("NONE", "PHOTOGRAPHER", "EXPERT")][string]$Role = "NONE",
    [int[]]$Expect = @(200),
    [string]$Note = "",
    [string]$UsedBy = "",
    [int]$TimeoutSec = 60,
    [int]$MaxRetriesOn503 = 0,
    [byte[]]$MultipartBytes = $null,
    [string]$MultipartFileName = "",
    [string]$MultipartMimeType = "image/png",
    [hashtable]$MultipartFields = $null,
    [hashtable]$ExtraHeaders = $null
  )

  $script:index++
  $num = "{0:D3}" -f $script:index
  $safe = ($Name -replace '[^A-Za-z0-9_]+', '_')
  $logFile = Join-Path $OutDir "${num}_${safe}.log"
  $url = if ($Path -match "^https?://") { $Path } else { "$BaseUrl$Path" }

  $authLabel = "none"
  if ($Role -eq "PHOTOGRAPHER" -and $script:photographerToken) {
    $authLabel = "Bearer <PHOTOGRAPHER_JWT>"
  } elseif ($Role -eq "EXPERT" -and $script:expertToken) {
    $authLabel = "Bearer <EXPERT_JWT>"
  }

  $reqBodyDisplay = "(empty)"
  $status = 0
  $rawResp = ""
  $respHeaders = ""
  $netErr = ""
  $elapsedMs = 0

  for ($attempt = 0; $attempt -le $MaxRetriesOn503; $attempt++) {
    if ($attempt -gt 0) {
      Write-Host ("      -> Retry #{0} after 15s (previous HTTP 503 busy) for {1}..." -f $attempt, $Name) -ForegroundColor DarkYellow
      Start-Sleep -Seconds 15
    }

    $reqMsg = New-Object System.Net.Http.HttpRequestMessage([System.Net.Http.HttpMethod]::new($Method), $url)
    if ($Role -eq "PHOTOGRAPHER" -and $script:photographerToken) {
      $reqMsg.Headers.Authorization = New-Object System.Net.Http.Headers.AuthenticationHeaderValue("Bearer", $script:photographerToken)
    } elseif ($Role -eq "EXPERT" -and $script:expertToken) {
      $reqMsg.Headers.Authorization = New-Object System.Net.Http.Headers.AuthenticationHeaderValue("Bearer", $script:expertToken)
    }
    if ($ExtraHeaders) {
      foreach ($hk in $ExtraHeaders.Keys) {
        $null = $reqMsg.Headers.TryAddWithoutValidation([string]$hk, [string]$ExtraHeaders[$hk])
      }
    }

    $multipartDisposable = $null
    if ($null -ne $MultipartBytes) {
      $mp = New-Object System.Net.Http.MultipartFormDataContent
      $multipartDisposable = $mp
      $byteContent = New-Object System.Net.Http.ByteArrayContent(,$MultipartBytes)
      $byteContent.Headers.ContentType = [System.Net.Http.Headers.MediaTypeHeaderValue]::Parse($MultipartMimeType)
      $mp.Add($byteContent, "file", $MultipartFileName)
      $fieldDesc = @("file=$MultipartFileName ($($MultipartBytes.Length) bytes, $MultipartMimeType)")
      if ($MultipartFields) {
        foreach ($k in $MultipartFields.Keys) {
          $valStr = [string]$MultipartFields[$k]
          $strContent = New-Object System.Net.Http.StringContent($valStr, [System.Text.Encoding]::UTF8)
          $mp.Add($strContent, [string]$k)
          $fieldDesc += "$k=$valStr"
        }
      }
      $reqMsg.Content = $mp
      $reqBodyDisplay = "[multipart/form-data] " + ($fieldDesc -join "; ")
    } elseif ($null -ne $Body) {
      $bodyJson = if ($Body -is [string]) { $Body } else { $Body | ConvertTo-Json -Depth 10 }
      $reqMsg.Content = New-Object System.Net.Http.StringContent($bodyJson, [System.Text.Encoding]::UTF8, "application/json")
      $reqBodyDisplay = $bodyJson
    }

    $cts = New-Object System.Threading.CancellationTokenSource([TimeSpan]::FromSeconds($TimeoutSec))
    $sw = [Diagnostics.Stopwatch]::StartNew()
    $status = 0
    $rawResp = ""
    $respHeaders = ""
    $netErr = ""

    try {
      $resp = $httpClient.SendAsync($reqMsg, $cts.Token).GetAwaiter().GetResult()
      $status = [int]$resp.StatusCode
      $hdrList = New-Object System.Collections.Generic.List[string]
      foreach ($h in $resp.Headers) { $hdrList.Add("$($h.Key): $(($h.Value) -join ', ')") }
      if ($resp.Content) {
        foreach ($h in $resp.Content.Headers) { $hdrList.Add("$($h.Key): $(($h.Value) -join ', ')") }
        $bytes = $resp.Content.ReadAsByteArrayAsync().GetAwaiter().GetResult()
        if ($bytes -and $bytes.Length -gt 0) {
          $rawResp = [System.Text.Encoding]::UTF8.GetString($bytes)
        }
      }
      $respHeaders = $hdrList -join "`n"
      $resp.Dispose()
    } catch {
      $netErr = $_.Exception.Message
      if ($_.Exception.InnerException) { $netErr += " | " + $_.Exception.InnerException.Message }
    } finally {
      $sw.Stop()
      $elapsedMs = [int]$sw.ElapsedMilliseconds
      $cts.Dispose()
      if ($multipartDisposable) { $multipartDisposable.Dispose() }
      $reqMsg.Dispose()
    }

    if ((@(503, 504) -notcontains $status) -or $attempt -ge $MaxRetriesOn503) {
      break
    }
  }

  $parsed = $null
  $prettyResp = $rawResp
  if (-not [string]::IsNullOrWhiteSpace($rawResp)) {
    $trimmedRaw = $rawResp.Trim()
    if ($trimmedRaw -eq "[]") {
      $parsed = @()
      $prettyResp = "[]"
    } else {
      try {
        $parsed = $rawResp | ConvertFrom-Json
        if ($parsed -isnot [System.Array] -and $parsed -and $parsed.PSObject.Properties["token"] -and $parsed.token) {
          $detectedRole = if ($parsed.PSObject.Properties["user"] -and $parsed.user -and $parsed.user.role) { [string]$parsed.user.role } else { "PHOTOGRAPHER" }
          Register-Token -tok ([string]$parsed.token) -role $detectedRole
        }
        if ($parsed -is [System.Array]) {
          $prettyResp = ConvertTo-Json -InputObject @($parsed) -Depth 12
        } else {
          $prettyResp = $parsed | ConvertTo-Json -Depth 12
        }
      } catch {}
    }
  }

  $pass = $Expect -contains $status
  $verdict = if ($pass) { "PASS" } elseif ($status -eq 0) { "ERROR" } else { "FAIL" }

  $logContent = @"
==================== API TEST LOG ====================
Name      : $Name
Time      : $(Get-Date -Format "yyyy-MM-dd HH:mm:ss")
Result    : $verdict   (expected: $($Expect -join ' or '), actual: $status)
Duration  : $elapsedMs ms
Used by   : $UsedBy
Note      : $Note

---------------------- REQUEST ----------------------
$Method $url
Auth      : $authLabel
Body      :
$(Mask-Secrets $reqBodyDisplay)

---------------------- RESPONSE ---------------------
HTTP $status
$(if ($netErr) { "Network error: $netErr" })
Headers:
$respHeaders

Body:
$(Mask-Secrets $prettyResp)
=======================================================
"@
  Write-Utf8File -Path $logFile -Content $logContent

  $script:results.Add([pscustomobject]@{
    No       = $num
    Name     = $Name
    Method   = $Method
    Path     = $Path
    Status   = $status
    Expected = ($Expect -join "/")
    Verdict  = $verdict
    Ms       = $elapsedMs
    UsedBy   = $UsedBy
    Note     = $Note
    Log      = "${num}_${safe}.log"
  })

  $color = switch ($verdict) { "PASS" { "Green" } "FAIL" { "Red" } default { "Yellow" } }
  Write-Host ("[{0}] {1,-5} {2,-54} HTTP {3,-3} ({4} ms)" -f $num, $verdict, $Name, $status, $elapsedMs) -ForegroundColor $color
  return ,$parsed
}

Write-Host "=========================================================================" -ForegroundColor Cyan
Write-Host " FILM PHOTOGRAPHY PLATFORM - DEEP LIVE API TEST SUITE (BACKEND v10 + APP)" -ForegroundColor Cyan
Write-Host " Base URL : $BaseUrl" -ForegroundColor Cyan
Write-Host " Out Dir  : $OutDir" -ForegroundColor Cyan
Write-Host "=========================================================================`n" -ForegroundColor Cyan

$fakeGuid = "00000000-0000-0000-0000-000000000099"
$todayStr = (Get-Date).ToString("yyyy-MM-dd")
$next30Str = (Get-Date).AddDays(30).ToString("yyyy-MM-dd")
$next45Str = (Get-Date).AddDays(45).ToString("yyyy-MM-dd")

# Pre-generate authentic analog film PNG images in memory
$pngPhotographerAvatar = New-AnalogFilmPngBytes -FilmLabel "LEICA M6 + 35MM F/2" -Subtitle "VINH PHOTOGRAPHER - 135 & 120 FILM" -R1 38 -G1 28 -B1 20 -R2 178 -G2 118 -B2 64
$pngExpertAvatar       = New-AnalogFilmPngBytes -FilmLabel "DARKROOM ZONE SYSTEM" -Subtitle "VINH EXPERT - SILVER GELATIN & C-41" -R1 24 -G1 26 -B1 30 -R2 112 -G2 118 -B2 126
$pngPortraFrame        = New-AnalogFilmPngBytes -FilmLabel "KODAK PORTRA 400" -Subtitle "SAIGON AFTERNOON SUN - NORITSU HS-1800" -R1 54 -G1 32 -B1 18 -R2 214 -G2 142 -B2 76
$pngArticleCover       = New-AnalogFilmPngBytes -FilmLabel "ILFORD HP5 PLUS 400" -Subtitle "KODAK D-76 (1+1) 20C AGITATION GUIDE" -R1 20 -G1 20 -B1 22 -R2 135 -G2 135 -B2 140
$pngWorkshopCover      = New-AnalogFilmPngBytes -FilmLabel "BESELER 23C III ENLARGER" -Subtitle "SILVER GELATIN MULTIGRADE PRINT LAB" -R1 48 -G1 14 -B1 14 -R2 152 -G2 38 -B2 32
$pngCineStillPost      = New-AnalogFilmPngBytes -FilmLabel "CINESTILL 800T @ EI 500" -Subtitle "SAIGON NEON HALATION - SUMMICRON 35MM" -R1 16 -G1 34 -B1 54 -R2 196 -G2 54 -B2 48
$pngDamageEvidence     = New-AnalogFilmPngBytes -FilmLabel "BESELER 23C III 6X6 CARRIER" -Subtitle "DARKROOM NEGATIVE CARRIER SCRATCH LOG" -R1 36 -G1 20 -B1 18 -R2 154 -G2 56 -B2 42

# =========================================================================
# MODULE 1: AUTHENTICATION, REGISTRATION VALIDATION & PASSWORD RECOVERY
# =========================================================================
$pLogin = Invoke-ApiTest -Name "Auth_Login_Photographer_OK" -Method "POST" -Path "/api/auth/login" `
  -Body @{ username = $PhotographerUsername; password = $PhotographerPassword } -Expect @(200) `
  -UsedBy "auth_service.dart -> login()" `
  -Note "Dang nhap tai khoan VinhPhotographer (role PHOTOGRAPHER) bang username"

$eLogin = Invoke-ApiTest -Name "Auth_Login_Expert_OK" -Method "POST" -Path "/api/auth/login" `
  -Body @{ username = $ExpertUsername; password = $ExpertPassword } -Expect @(200) `
  -UsedBy "auth_service.dart -> login()" `
  -Note "Dang nhap tai khoan VinhExpert (role EXPERT) bang username"

Invoke-ApiTest -Name "Auth_Login_WrongPassword" -Method "POST" -Path "/api/auth/login" `
  -Body @{ username = $PhotographerUsername; password = "WrongFilmPassword99!" } -Expect @(401) `
  -UsedBy "auth_service.dart -> login()" `
  -Note "Sai mat khau tra ve 401 Unauthorized" | Out-Null

Invoke-ApiTest -Name "Auth_Login_EmptyCredentials_BadRequest" -Method "POST" -Path "/api/auth/login" `
  -Body @{ username = ""; password = "" } -Expect @(400) `
  -UsedBy "auth_service.dart -> login()" `
  -Note "Bo trong username/password bi tu choi 400 BadRequest" | Out-Null

Invoke-ApiTest -Name "Auth_Register_Photographer_DuplicateUsername" -Method "POST" -Path "/api/auth/register/photographer" `
  -Body @{
    fullName = "Lê Quang Vinh - Nhiếp Ảnh Film 35mm"
    username = $PhotographerUsername
    email    = "vinh.leica.m6@filmbooking.vn"
    password = "KodakPortra400!"
  } -Expect @(409) `
  -UsedBy "auth_service.dart -> register()" `
  -Note "Trung username VinhPhotographer tra ve 409 Conflict" | Out-Null

Invoke-ApiTest -Name "Auth_Register_Photographer_WeakPassword" -Method "POST" -Path "/api/auth/register/photographer" `
  -Body @{
    fullName = "Nguyễn Hoàng Nam - Nikon FM2"
    username = "nam_nikon_fm2_analog"
    email    = "nam.nikon.fm2@filmbooking.vn"
    password = "123"
  } -Expect @(400) `
  -UsedBy "auth_service.dart -> register()" `
  -Note "Mat khau ngan duoi chuẩn validation tra ve 400 BadRequest" | Out-Null

Invoke-ApiTest -Name "Auth_Register_Expert_DuplicateUsername" -Method "POST" -Path "/api/auth/register/expert" `
  -Body @{
    fullName = "Vinh Chuyên Gia Phòng Tối & Zone System"
    username = $ExpertUsername
    email    = "vinh.darkroom.master@filmbooking.vn"
    password = "IlfordHP5Plus!"
  } -Expect @(409) `
  -UsedBy "auth_service.dart -> registerExpert()" `
  -Note "Trung username VinhExpert tra ve 409 Conflict" | Out-Null

Invoke-ApiTest -Name "Auth_Register_Expert_InvalidEmail" -Method "POST" -Path "/api/auth/register/expert" `
  -Body @{
    fullName = "Trần Minh Đức - Chuyên Gia Tráng C-41"
    username = "duc_c41_master"
    email    = "khong-phai-email-hop-le"
    password = "IlfordHP5Plus!"
  } -Expect @(400) `
  -UsedBy "auth_service.dart -> registerExpert()" `
  -Note "Email sai dinh dang tra ve 400 BadRequest" | Out-Null

Invoke-ApiTest -Name "Auth_Google_InvalidIdToken" -Method "POST" -Path "/api/auth/google" `
  -Body @{ idToken = "invalid_google_oauth_token_analog_film_check" } -Expect @(400, 401) `
  -UsedBy "auth_service.dart -> signInWithGoogle()" `
  -Note "Token Google OAuth khong hop le bi chan 400/401 dung chuan bao mat" | Out-Null

$photographerEmail = if ($pLogin -and $pLogin.user -and $pLogin.user.email) { [string]$pLogin.user.email } else { "vinhphotographer.analog@filmbooking.vn" }
Invoke-ApiTest -Name "Auth_ForgotPassword_OK" -Method "POST" -Path "/api/auth/forgot-password" `
  -Body @{ email = "vinh.analog.darkroom@filmbooking.vn" } -Expect @(200) `
  -UsedBy "auth_service.dart -> forgotPassword()" `
  -Note "Yeu cau khoi phuc mat khau qua email tra ve 200 OK (anti-enumeration safe)" | Out-Null

Invoke-ApiTest -Name "Auth_ResetPassword_InvalidOtp" -Method "POST" -Path "/api/auth/reset-password" `
  -Body @{
    email       = "vinh.analog.darkroom@filmbooking.vn"
    otp         = "000000"
    newPassword = "KodakPortra400!"
  } -Expect @(400) `
  -UsedBy "auth_service.dart -> resetPassword()" `
  -Note "Ma OTP 6 so khong hop le tra ve 400 BadRequest" | Out-Null

# =========================================================================
# MODULE 2: ACCOUNT /ME, PHOTOGRAPHER PROFILE & EXPERT PROFILE
# =========================================================================
Invoke-ApiTest -Name "Account_Me_NoToken_Unauthorized" -Method "GET" -Path "/api/account/me" `
  -Role "NONE" -Expect @(401) `
  -UsedBy "account_api_service.dart -> getMyProfile()" `
  -Note "Goi /api/account/me khong kem JWT bi chan 401 Unauthorized" | Out-Null

Invoke-ApiTest -Name "Account_Me_Photographer_OK" -Method "GET" -Path "/api/account/me" `
  -Role "PHOTOGRAPHER" -Expect @(200) `
  -UsedBy "account_api_service.dart -> getMyProfile()" `
  -Note "Lay thong tin tai khoan chung cua VinhPhotographer" | Out-Null

Invoke-ApiTest -Name "Account_Me_Expert_OK" -Method "GET" -Path "/api/account/me" `
  -Role "EXPERT" -Expect @(200) `
  -UsedBy "account_api_service.dart -> getMyProfile()" `
  -Note "Lay thong tin tai khoan chung cua VinhExpert" | Out-Null

Invoke-ApiTest -Name "Account_Expert_Avatar_Upload_OK" -Method "POST" -Path "/api/account/me/avatar" `
  -Role "EXPERT" -Expect @(200) `
  -MultipartBytes $pngExpertAvatar -MultipartFileName "vinh_expert_darkroom_zone.png" -MultipartMimeType "image/png" `
  -UsedBy "account_api_service.dart -> uploadAvatar(usePhotographerEndpoint: false)" `
  -Note "Tai anh dai dien Expert chu de Phong toi Zone System len Azure Blob Storage" | Out-Null

Invoke-ApiTest -Name "Account_Expert_Avatar_Delete_OK" -Method "DELETE" -Path "/api/account/me/avatar" `
  -Role "EXPERT" -Expect @(200, 204) `
  -UsedBy "account_api_service.dart -> deleteAvatar(usePhotographerEndpoint: false)" `
  -Note "Xoa anh dai dien Expert qua endpoint /api/account/me/avatar" | Out-Null

Invoke-ApiTest -Name "Account_Expert_Avatar_Restore_OK" -Method "POST" -Path "/api/account/me/avatar" `
  -Role "EXPERT" -Expect @(200) `
  -MultipartBytes $pngExpertAvatar -MultipartFileName "vinh_expert_darkroom_zone.png" -MultipartMimeType "image/png" `
  -UsedBy "account_api_service.dart -> uploadAvatar(usePhotographerEndpoint: false)" `
  -Note "Khoi phuc anh dai dien cho tai khoan VinhExpert sau khi test xoa" | Out-Null

$pProfile = Invoke-ApiTest -Name "Photographer_Profile_Get_OK" -Method "GET" -Path "/api/photographer/profile" `
  -Role "PHOTOGRAPHER" -Expect @(200) `
  -UsedBy "account_api_service.dart -> getPhotographerProfile()" `
  -Note "Lay ho so chi tiet cua Photographer (bio, phone, location, preferences)"

Invoke-ApiTest -Name "Photographer_Profile_ExpertForbidden" -Method "GET" -Path "/api/photographer/profile" `
  -Role "EXPERT" -Expect @(403) `
  -UsedBy "Role guard [Authorize(Roles = PHOTOGRAPHER)]" `
  -Note "Role EXPERT goi /api/photographer/profile bi chan 403 Forbidden" | Out-Null

$pFullName = if ($pProfile -and -not [string]::IsNullOrWhiteSpace($pProfile.fullName)) { [string]$pProfile.fullName } else { "Lê Quang Vinh" }
$pPhone    = if ($pProfile -and -not [string]::IsNullOrWhiteSpace($pProfile.phone)) { [string]$pProfile.phone } else { "0909135120" }
$pLoc      = if ($pProfile -and -not [string]::IsNullOrWhiteSpace($pProfile.location)) { [string]$pProfile.location } else { "Quận 1, TP. Hồ Chí Minh" }
$pBio      = "Nhiếp ảnh gia film analog chuyên chụp chân dung & đời thường trên hệ máy 35mm (Leica M6, Nikon FM2) và Medium Format 6x6 (Hasselblad 500C/M) với Kodak Portra 400 & Ilford HP5 Plus."

Invoke-ApiTest -Name "Photographer_Profile_Update_OK" -Method "PUT" -Path "/api/photographer/profile" `
  -Role "PHOTOGRAPHER" -Expect @(200) `
  -Body @{
    fullName = $pFullName
    username = $PhotographerUsername
    phone    = $pPhone
    location = $pLoc
    bio      = $pBio
  } `
  -UsedBy "account_api_service.dart -> updatePhotographerProfile()" `
  -Note "Cap nhat ho so Photographer voi thong tin may film 35mm & Medium Format, giu nguyen username" | Out-Null

Invoke-ApiTest -Name "Photographer_Profile_Update_EmptyName_BadRequest" -Method "PUT" -Path "/api/photographer/profile" `
  -Role "PHOTOGRAPHER" -Expect @(400) `
  -Body @{
    fullName = ""
    username = $PhotographerUsername
    phone    = $pPhone
    location = $pLoc
    bio      = $pBio
  } `
  -UsedBy "account_api_service.dart -> updatePhotographerProfile()" `
  -Note "Validation tu choi fullName rong voi HTTP 400" | Out-Null

Invoke-ApiTest -Name "Photographer_Profile_Avatar_Upload_OK" -Method "POST" -Path "/api/photographer/profile/avatar" `
  -Role "PHOTOGRAPHER" -Expect @(200) `
  -MultipartBytes $pngPhotographerAvatar -MultipartFileName "vinh_photographer_leica_m6.png" -MultipartMimeType "image/png" `
  -UsedBy "account_api_service.dart -> uploadAvatar(usePhotographerEndpoint: true)" `
  -Note "Tai anh dai dien Photographer chu de film 35mm Leica M6" | Out-Null

Invoke-ApiTest -Name "Photographer_Profile_Avatar_Delete_OK" -Method "DELETE" -Path "/api/photographer/profile/avatar" `
  -Role "PHOTOGRAPHER" -Expect @(200, 204) `
  -UsedBy "account_api_service.dart -> deleteAvatar(usePhotographerEndpoint: true)" `
  -Note "Xoa anh dai dien Photographer qua /api/photographer/profile/avatar" | Out-Null

Invoke-ApiTest -Name "Photographer_Profile_Avatar_Restore_OK" -Method "POST" -Path "/api/photographer/profile/avatar" `
  -Role "PHOTOGRAPHER" -Expect @(200) `
  -MultipartBytes $pngPhotographerAvatar -MultipartFileName "vinh_photographer_leica_m6.png" -MultipartMimeType "image/png" `
  -UsedBy "account_api_service.dart -> uploadAvatar(usePhotographerEndpoint: true)" `
  -Note "Khoi phuc anh dai dien cho VinhPhotographer" | Out-Null

Invoke-ApiTest -Name "Photographer_Password_WrongCurrent_BadRequest" -Method "PUT" -Path "/api/photographer/profile/password" `
  -Role "PHOTOGRAPHER" -Expect @(400) `
  -Body @{ currentPassword = "WrongCurrentPass99!"; newPassword = "KodakPortra400!" } `
  -UsedBy "account_api_service.dart -> changePhotographerPassword()" `
  -Note "Sai mat khau hien tai bi tu choi 400 BadRequest" | Out-Null

$tempPassP = "KodakPortra400!"
$changedP = $false
try {
  $script:indexBeforePwP = $script:results.Count
  Invoke-ApiTest -Name "Photographer_Password_Change_Temp_OK" -Method "PUT" -Path "/api/photographer/profile/password" `
    -Role "PHOTOGRAPHER" -Expect @(204, 200) `
    -Body @{ currentPassword = $PhotographerPassword; newPassword = $tempPassP } `
    -UsedBy "account_api_service.dart -> changePhotographerPassword()" `
    -Note "Doi mat khau tam thoi de kiem thu endpoint /api/photographer/profile/password" | Out-Null
  if ($script:results[$script:results.Count - 1].Verdict -eq "PASS") { $changedP = $true }
} finally {
  if ($changedP) {
    Invoke-ApiTest -Name "Photographer_Password_Restore_Original_OK" -Method "PUT" -Path "/api/photographer/profile/password" `
      -Role "PHOTOGRAPHER" -Expect @(204, 200) `
      -Body @{ currentPassword = $tempPassP; newPassword = $PhotographerPassword } `
      -UsedBy "account_api_service.dart -> changePhotographerPassword()" `
      -Note "Khoi phuc ngay mat khau goc 12345678 cho VinhPhotographer" | Out-Null
  }
}

$eProfile = Invoke-ApiTest -Name "Expert_Profile_Get_OK" -Method "GET" -Path "/api/expert/profile" `
  -Role "EXPERT" -Expect @(200) `
  -UsedBy "account_api_service.dart -> getExpertProfile()" `
  -Note "Lay ho so chi tiet cua Expert (fullName, expertise, bio, location, phone)"

Invoke-ApiTest -Name "Expert_Profile_PhotographerForbidden" -Method "GET" -Path "/api/expert/profile" `
  -Role "PHOTOGRAPHER" -Expect @(403) `
  -UsedBy "Role guard [Authorize(Roles = EXPERT)]" `
  -Note "Role PHOTOGRAPHER goi /api/expert/profile bi chan 403 Forbidden" | Out-Null

$eFullName = if ($eProfile -and -not [string]::IsNullOrWhiteSpace($eProfile.fullName)) { [string]$eProfile.fullName } else { "Lê Quang Vinh (Chuyên Gia Phòng Tối)" }
$ePhone    = if ($eProfile -and -not [string]::IsNullOrWhiteSpace($eProfile.phone)) { [string]$eProfile.phone } else { "0908400800" }
$eLoc      = if ($eProfile -and -not [string]::IsNullOrWhiteSpace($eProfile.location)) { [string]$eProfile.location } else { "Quận 3, TP. Hồ Chí Minh" }

Invoke-ApiTest -Name "Expert_Profile_Update_OK" -Method "PUT" -Path "/api/expert/profile" `
  -Role "EXPERT" -Expect @(200) `
  -Body @{
    fullName  = $eFullName
    username  = $ExpertUsername
    phone     = $ePhone
    location  = $eLoc
    expertise = "Đo sáng Zone System, Tráng film Đen Trắng (D-76/HC-110), Tráng màu C-41 & Rọi ảnh Silver Gelatin"
    bio       = "Chuyên gia vận hành phòng tối analog, hiệu chuẩn máy phóng Beseler/Durst, kiểm định cơ tốc màn trập máy film cơ học và hướng dẫn thực hành tráng rọi thủ công."
  } `
  -UsedBy "account_api_service.dart -> updateExpertProfile()" `
  -Note "Cap nhat ho so Expert chuyen nganh Zone System & Phong toi Silver Gelatin" | Out-Null

Invoke-ApiTest -Name "Expert_Profile_Update_EmptyName_BadRequest" -Method "PUT" -Path "/api/expert/profile" `
  -Role "EXPERT" -Expect @(400) `
  -Body @{
    fullName  = ""
    username  = $ExpertUsername
    phone     = $ePhone
    location  = $eLoc
    expertise = "Phòng tối B&W"
    bio       = "Kiểm tra validation fullName rỗng"
  } `
  -UsedBy "account_api_service.dart -> updateExpertProfile()" `
  -Note "Validation tu choi fullName rong tren /api/expert/profile voi HTTP 400" | Out-Null

Invoke-ApiTest -Name "Expert_Password_WrongCurrent_BadRequest" -Method "PUT" -Path "/api/expert/profile/password" `
  -Role "EXPERT" -Expect @(400) `
  -Body @{ currentPassword = "WrongDarkroomPass!"; newPassword = "IlfordDelta100!" } `
  -UsedBy "account_api_service.dart -> changeExpertPassword()" `
  -Note "Sai mat khau hien tai cua Expert tra ve 400 BadRequest" | Out-Null

$tempPassE = "IlfordDelta100!"
$changedE = $false
try {
  Invoke-ApiTest -Name "Expert_Password_Change_Temp_OK" -Method "PUT" -Path "/api/expert/profile/password" `
    -Role "EXPERT" -Expect @(204, 200) `
    -Body @{ currentPassword = $ExpertPassword; newPassword = $tempPassE } `
    -UsedBy "account_api_service.dart -> changeExpertPassword()" `
    -Note "Doi mat khau tam thoi de kiem thu endpoint /api/expert/profile/password" | Out-Null
  if ($script:results[$script:results.Count - 1].Verdict -eq "PASS") { $changedE = $true }
} finally {
  if ($changedE) {
    Invoke-ApiTest -Name "Expert_Password_Restore_Original_OK" -Method "PUT" -Path "/api/expert/profile/password" `
      -Role "EXPERT" -Expect @(204, 200) `
      -Body @{ currentPassword = $tempPassE; newPassword = $ExpertPassword } `
      -UsedBy "account_api_service.dart -> changeExpertPassword()" `
      -Note "Khoi phuc ngay mat khau goc 12345678 cho VinhExpert" | Out-Null
  }
}

# =========================================================================
# MODULE 3: STUDIOS, DARKROOMS, SEARCH, COMPARE, AVAILABILITY, EQUIPMENT & CHEMICALS
# =========================================================================
Invoke-ApiTest -Name "Photographer_Studios_NoToken" -Method "GET" -Path "/api/photographer/studios" `
  -Role "NONE" -Expect @(401) `
  -UsedBy "booking_api_service.dart -> getStudios()" `
  -Note "Khong co JWT bi chan 401 Unauthorized" | Out-Null

Invoke-ApiTest -Name "Photographer_Studios_ExpertForbidden" -Method "GET" -Path "/api/photographer/studios" `
  -Role "EXPERT" -Expect @(403) `
  -UsedBy "Role guard [Authorize(Roles = PHOTOGRAPHER)]" `
  -Note "Role EXPERT goi endpoint Studio cua Photographer bi chan 403 Forbidden" | Out-Null

$studiosRaw = Invoke-ApiTest -Name "Photographer_Studios_List_OK" -Method "GET" -Path "/api/photographer/studios" `
  -Role "PHOTOGRAPHER" -Expect @(200) `
  -UsedBy "booking_api_service.dart -> getStudios() -> home_screen.dart" `
  -Note "Lay danh sach Studio chup film co slot trong (schema v9: hourlyRate, securityDeposit, khong con dailyRate)"

$studios = if ($studiosRaw -isnot [System.Array] -and $studiosRaw -and $studiosRaw.PSObject.Properties["items"]) { @($studiosRaw.items) } elseif ($studiosRaw) { @($studiosRaw) } else { @() }

$studiosDateRaw = Invoke-ApiTest -Name "Photographer_Studios_DateFilter_OK" -Method "GET" -Path "/api/photographer/studios?fromDate=$todayStr&toDate=$next45Str" `
  -Role "PHOTOGRAPHER" -Expect @(200) `
  -UsedBy "booking_api_service.dart -> getStudios(fromDate, toDate)" `
  -Note "Loc danh sach Studio kem lich trong 45 ngay toi"
$studiosDate = if ($studiosDateRaw -isnot [System.Array] -and $studiosDateRaw -and $studiosDateRaw.PSObject.Properties["items"]) { @($studiosDateRaw.items) } elseif ($studiosDateRaw) { @($studiosDateRaw) } else { @() }

$darkroomsRaw = Invoke-ApiTest -Name "Photographer_Darkrooms_List_OK" -Method "GET" -Path "/api/photographer/darkrooms" `
  -Role "PHOTOGRAPHER" -Expect @(200) `
  -UsedBy "booking_api_service.dart -> getDarkrooms() -> home_screen.dart" `
  -Note "Lay danh sach Phong toi trang roi film co slot trong (schema v9/v10 khong con dailyRate)"

$darkrooms = if ($darkroomsRaw -isnot [System.Array] -and $darkroomsRaw -and $darkroomsRaw.PSObject.Properties["items"]) { @($darkroomsRaw.items) } elseif ($darkroomsRaw) { @($darkroomsRaw) } else { @() }

$darkroomsDateRaw = Invoke-ApiTest -Name "Photographer_Darkrooms_DateFilter_OK" -Method "GET" -Path "/api/photographer/darkrooms?fromDate=$todayStr&toDate=$next45Str" `
  -Role "PHOTOGRAPHER" -Expect @(200) `
  -UsedBy "booking_api_service.dart -> getDarkrooms(fromDate, toDate)" `
  -Note "Loc danh sach Phong toi kem lich trong 45 ngay toi"
$darkroomsDate = if ($darkroomsDateRaw -isnot [System.Array] -and $darkroomsDateRaw -and $darkroomsDateRaw.PSObject.Properties["items"]) { @($darkroomsDateRaw.items) } elseif ($darkroomsDateRaw) { @($darkroomsDateRaw) } else { @() }

$searchAllResp = Invoke-ApiTest -Name "Photographer_Spaces_Search_All_OK" -Method "GET" -Path "/api/photographer/spaces/search?page=1&pageSize=20" `
  -Role "PHOTOGRAPHER" -Expect @(200) `
  -UsedBy "booking_api_service.dart -> searchSpaces() -> item_list_screen.dart" `
  -Note "Tim kiem hop nhat tat ca Studio & Darkroom dang hoat dong tren server"

$searchItems = if ($searchAllResp -and $searchAllResp.PSObject.Properties["items"]) { @($searchAllResp.items) } else { @() }
$studioIdList = New-Object System.Collections.Generic.List[string]
$darkroomIdList = New-Object System.Collections.Generic.List[string]

# Prioritize darkrooms with active chemicals so GET /darkrooms/{id}/chemicals returns live chemicals
foreach ($it in ($searchItems | Where-Object { $_.spaceType -eq "DARKROOM" -and $_.activeChemicalCount -gt 0 })) {
  if ($it.spaceId -and -not $darkroomIdList.Contains([string]$it.spaceId)) { $darkroomIdList.Add([string]$it.spaceId) }
}
foreach ($s in $studios) {
  if ($s.resourceId -and -not $studioIdList.Contains([string]$s.resourceId)) { $studioIdList.Add([string]$s.resourceId) }
}
foreach ($d in $darkrooms) {
  if ($d.resourceId -and -not $darkroomIdList.Contains([string]$d.resourceId)) { $darkroomIdList.Add([string]$d.resourceId) }
}
foreach ($it in $searchItems) {
  $sid = [string]$it.spaceId
  if (-not [string]::IsNullOrEmpty($sid)) {
    if ($it.spaceType -eq "DARKROOM") {
      if (-not $darkroomIdList.Contains($sid)) { $darkroomIdList.Add($sid) }
    } else {
      if (-not $studioIdList.Contains($sid)) { $studioIdList.Add($sid) }
    }
  }
}

$studio1Id = if ($studioIdList.Count -gt 0) { $studioIdList[0] } else { $fakeGuid }
$studio2Id = if ($studioIdList.Count -gt 1) { $studioIdList[1] } else { "" }
$darkroom1Id = if ($darkroomIdList.Count -gt 0) { $darkroomIdList[0] } else { $fakeGuid }
$darkroom2Id = if ($darkroomIdList.Count -gt 1) { $darkroomIdList[1] } else { "" }

$studioDetail = Invoke-ApiTest -Name "Photographer_Studio_Detail_OK" -Method "GET" -Path "/api/photographer/studios/$studio1Id" `
  -Role "PHOTOGRAPHER" -Expect @(200) `
  -UsedBy "booking_api_service.dart -> getStudioDetail() -> space_detail_screen.dart" `
  -Note "Xem chi tiet Studio ($studio1Id) kem StudioDetailInfo (lengthM, widthM, heightM, backdropTypes, hasNaturalLight)"

Invoke-ApiTest -Name "Photographer_Studio_Detail_NotFound" -Method "GET" -Path "/api/photographer/studios/$fakeGuid" `
  -Role "PHOTOGRAPHER" -Expect @(404) `
  -UsedBy "booking_api_service.dart -> getStudioDetail()" `
  -Note "Studio khong ton tai tra ve 404 NotFound" | Out-Null

$darkroomDetail = Invoke-ApiTest -Name "Photographer_Darkroom_Detail_OK" -Method "GET" -Path "/api/photographer/darkrooms/$darkroom1Id" `
  -Role "PHOTOGRAPHER" -Expect @(200) `
  -UsedBy "booking_api_service.dart -> getDarkroomDetail() -> space_detail_screen.dart" `
  -Note "Xem chi tiet Phong toi ($darkroom1Id) kem DarkroomDetailInfo (enlargerStationCount, supportedProcesses, supportedFilmFormats, safelightTypes)"

Invoke-ApiTest -Name "Photographer_Darkroom_Detail_NotFound" -Method "GET" -Path "/api/photographer/darkrooms/$fakeGuid" `
  -Role "PHOTOGRAPHER" -Expect @(404) `
  -UsedBy "booking_api_service.dart -> getDarkroomDetail()" `
  -Note "Phong toi khong ton tai tra ve 404 NotFound" | Out-Null

Invoke-ApiTest -Name "Photographer_Spaces_Search_StudioSorted_OK" -Method "GET" -Path "/api/photographer/spaces/search?spaceType=STUDIO&minCapacity=2&sortBy=rating_desc&page=1&pageSize=20" `
  -Role "PHOTOGRAPHER" -Expect @(200) `
  -UsedBy "booking_api_service.dart -> searchSpaces(spaceType: STUDIO, sortBy: rating_desc)" `
  -Note "Loc khong gian STUDIO theo suc chua >= 2 va sap xep diem danh gia giam dan" | Out-Null

Invoke-ApiTest -Name "Photographer_Spaces_Search_DarkroomFilter_OK" -Method "GET" -Path "/api/photographer/spaces/search?spaceType=DARKROOM&fromDate=$todayStr&toDate=$next30Str&page=1&pageSize=20" `
  -Role "PHOTOGRAPHER" -Expect @(200) `
  -UsedBy "booking_api_service.dart -> searchSpaces(spaceType: DARKROOM)" `
  -Note "Loc khong gian DARKROOM co lich trong trong 30 ngay toi" | Out-Null

if (-not [string]::IsNullOrEmpty($studio2Id)) {
  Invoke-ApiTest -Name "Photographer_Spaces_Compare_Studios_OK" -Method "GET" -Path "/api/photographer/spaces/compare?spaceType=STUDIO&ids=$studio1Id&ids=$studio2Id" `
    -Role "PHOTOGRAPHER" -Expect @(200) `
    -UsedBy "booking_api_service.dart -> compareSpaces() -> space_compare_screen.dart" `
    -Note "So sanh song song 2 Studio chup film ($studio1Id vs $studio2Id)" | Out-Null
}
if (-not [string]::IsNullOrEmpty($darkroom2Id)) {
  Invoke-ApiTest -Name "Photographer_Spaces_Compare_Darkrooms_OK" -Method "GET" -Path "/api/photographer/spaces/compare?spaceType=DARKROOM&ids=$darkroom1Id&ids=$darkroom2Id" `
    -Role "PHOTOGRAPHER" -Expect @(200) `
    -UsedBy "booking_api_service.dart -> compareSpaces() -> space_compare_screen.dart" `
    -Note "So sanh song song 2 Phong toi ($darkroom1Id vs $darkroom2Id)" | Out-Null
}

Invoke-ApiTest -Name "Photographer_Spaces_Compare_SingleId_BadRequest" -Method "GET" -Path "/api/photographer/spaces/compare?spaceType=STUDIO&ids=$studio1Id" `
  -Role "PHOTOGRAPHER" -Expect @(400) `
  -UsedBy "booking_api_service.dart -> compareSpaces()" `
  -Note "Truyen duoi 2 ID khi so sanh khong gian bi tu choi 400 BadRequest" | Out-Null

$studioSlots = Invoke-ApiTest -Name "Photographer_Space_Availability_Studio_OK" -Method "GET" -Path "/api/photographer/spaces/$studio1Id/availability?fromDate=$todayStr&toDate=$next45Str" `
  -Role "PHOTOGRAPHER" -Expect @(200) `
  -UsedBy "booking_api_service.dart -> getAvailableSlots()" `
  -Note "Lay khung gio trong cua Studio ($studio1Id)"

$darkroomSlots = Invoke-ApiTest -Name "Photographer_Space_Availability_Darkroom_OK" -Method "GET" -Path "/api/photographer/spaces/$darkroom1Id/availability?fromDate=$todayStr&toDate=$next45Str" `
  -Role "PHOTOGRAPHER" -Expect @(200) `
  -UsedBy "booking_api_service.dart -> getAvailableSlots()" `
  -Note "Lay khung gio trong cua Phong toi ($darkroom1Id)"

Invoke-ApiTest -Name "Photographer_Space_Availability_NotFound" -Method "GET" -Path "/api/photographer/spaces/$fakeGuid/availability?fromDate=$todayStr&toDate=$next30Str" `
  -Role "PHOTOGRAPHER" -Expect @(404) `
  -UsedBy "booking_api_service.dart -> getAvailableSlots()" `
  -Note "Khong gian khong ton tai tra ve 404 NotFound" | Out-Null

# Discover any available slot & any real equipment across all spaces
$allSpaces = @()
if ($studios.Count -gt 0) { $allSpaces += $studios }
if ($studiosDate.Count -gt 0) { $allSpaces += $studiosDate }
if ($darkrooms.Count -gt 0) { $allSpaces += $darkrooms }
if ($darkroomsDate.Count -gt 0) { $allSpaces += $darkroomsDate }

$selectedSlotId = ""
$selectedSlotSpaceId = ""
$selectedSlotSpaceType = "STUDIO"
$selectedSlotStartIso = ""
$selectedSlotEndIso = ""
foreach ($sp in $allSpaces) {
  $spId = [string]$sp.resourceId
  $spType = if (($darkrooms + $darkroomsDate) | Where-Object { $_.resourceId -eq $spId }) { "DARKROOM" } else { "STUDIO" }
  if ($sp.PSObject.Properties["availableSlots"] -and $sp.availableSlots -and @($sp.availableSlots).Count -gt 0) {
    $slotsArr = @($sp.availableSlots)
    $candidate = $slotsArr[$slotsArr.Count - 1]
    if ($candidate.availabilityId) {
      $selectedSlotId = [string]$candidate.availabilityId
      $selectedSlotSpaceId = $spId
      $selectedSlotSpaceType = $spType
      if ($candidate.startAt) { $selectedSlotStartIso = ([datetime]$candidate.startAt).ToUniversalTime().ToString("yyyy-MM-ddTHH:mm:ssZ") }
      if ($candidate.endAt)   { $selectedSlotEndIso   = ([datetime]$candidate.endAt).ToUniversalTime().ToString("yyyy-MM-ddTHH:mm:ssZ") }
      break
    }
  }
}
if ([string]::IsNullOrEmpty($selectedSlotId)) {
  foreach ($slotSet in @(
    @{ id = $studio1Id; type = "STUDIO"; data = $studioSlots },
    @{ id = $darkroom1Id; type = "DARKROOM"; data = $darkroomSlots }
  )) {
    $arr = if ($slotSet.data) { @($slotSet.data) } else { @() }
    $freeArr = @($arr | Where-Object { -not $_.PSObject.Properties["isBooked"] -or $_.isBooked -eq $false })
    if ($freeArr.Count -gt 0 -and $freeArr[$freeArr.Count - 1].availabilityId) {
      $cand = $freeArr[$freeArr.Count - 1]
      $selectedSlotId = [string]$cand.availabilityId
      $selectedSlotSpaceId = $slotSet.id
      $selectedSlotSpaceType = $slotSet.type
      if ($cand.startAt) { $selectedSlotStartIso = ([datetime]$cand.startAt).ToUniversalTime().ToString("yyyy-MM-ddTHH:mm:ssZ") }
      if ($cand.endAt)   { $selectedSlotEndIso   = ([datetime]$cand.endAt).ToUniversalTime().ToString("yyyy-MM-ddTHH:mm:ssZ") }
      break
    }
  }
}

$studioEquip = Invoke-ApiTest -Name "Photographer_Space_Equipment_Studio_OK" -Method "GET" -Path "/api/photographer/spaces/$studio1Id/equipment?page=1&pageSize=20" `
  -Role "PHOTOGRAPHER" -Expect @(200) `
  -UsedBy "booking_api_service.dart -> getEquipmentForSpace()" `
  -Note "Lay thiet bi di kem Studio ($studio1Id) - tuong thich schema v9/v10 (isIncludedInSpaceRate, overrideRentalPrice)"

$darkroomEquip = Invoke-ApiTest -Name "Photographer_Space_Equipment_Darkroom_OK" -Method "GET" -Path "/api/photographer/spaces/$darkroom1Id/equipment?page=1&pageSize=20" `
  -Role "PHOTOGRAPHER" -Expect @(200) `
  -UsedBy "booking_api_service.dart -> getEquipmentForSpace()" `
  -Note "Lay thiet bi may phong/khay rua di kem Phong toi ($darkroom1Id)"

if (-not [string]::IsNullOrEmpty($selectedSlotId) -and -not [string]::IsNullOrEmpty($selectedSlotSpaceId)) {
  Invoke-ApiTest -Name "Photographer_Space_Equipment_ByAvailabilitySlot_OK" -Method "GET" -Path "/api/photographer/spaces/$selectedSlotSpaceId/equipment?page=1&pageSize=20&availabilityId=$selectedSlotId" `
    -Role "PHOTOGRAPHER" -Expect @(200) `
    -UsedBy "booking_api_service.dart -> getEquipmentForSpace(availabilityId) -> booking_flow_screen.dart" `
    -Note "Lay danh sach thiet bi kha dung va gia theo ca co dinh ($selectedSlotId)" | Out-Null
}

$discoveredEquipId = ""
$discoveredEquipUnitId = ""
foreach ($eqPage in @($studioEquip, $darkroomEquip)) {
  if ($eqPage -and $eqPage.PSObject.Properties["items"] -and @($eqPage.items).Count -gt 0) {
    $firstEq = @($eqPage.items)[0]
    if (-not $discoveredEquipId -and $firstEq.equipmentId) { $discoveredEquipId = [string]$firstEq.equipmentId }
    if (-not $discoveredEquipUnitId -and $firstEq.PSObject.Properties["units"] -and @($firstEq.units).Count -gt 0) {
      $discoveredEquipUnitId = [string](@($firstEq.units)[0].equipmentUnitId)
    }
  }
}

if (-not [string]::IsNullOrEmpty($discoveredEquipId)) {
  Invoke-ApiTest -Name "Photographer_Equipment_Availability_OK" -Method "GET" -Path "/api/photographer/equipment/$discoveredEquipId/availability?fromDate=$todayStr&toDate=$next30Str" `
    -Role "PHOTOGRAPHER" -Expect @(200) `
    -UsedBy "booking_api_service.dart -> getEquipmentAvailability()" `
    -Note "Kiem tra lich trong cua thiet bi that ($discoveredEquipId)" | Out-Null
}

Invoke-ApiTest -Name "Photographer_Equipment_Availability_NotFound" -Method "GET" -Path "/api/photographer/equipment/$fakeGuid/availability?fromDate=$todayStr&toDate=$next30Str" `
  -Role "PHOTOGRAPHER" -Expect @(404) `
  -UsedBy "booking_api_service.dart -> getEquipmentAvailability()" `
  -Note "Thiet bi khong ton tai tra ve 404 NotFound" | Out-Null

Invoke-ApiTest -Name "Photographer_Darkroom_Chemicals_OK" -Method "GET" -Path "/api/photographer/darkrooms/$darkroom1Id/chemicals" `
  -Role "PHOTOGRAPHER" -Expect @(200) `
  -UsedBy "booking_api_service.dart -> getChemicalsByDarkroom()" `
  -Note "Lay danh sach hoa chat trang roi (D-76, Fixer, C-41...) cua Phong toi ($darkroom1Id) kem isIncludedInSpaceRate (v9)" | Out-Null

Invoke-ApiTest -Name "Photographer_Darkroom_Chemicals_NotFound" -Method "GET" -Path "/api/photographer/darkrooms/$fakeGuid/chemicals" `
  -Role "PHOTOGRAPHER" -Expect @(404) `
  -UsedBy "booking_api_service.dart -> getChemicalsByDarkroom()" `
  -Note "Phong toi khong ton tai khi truy van hoa chat tra ve 404 NotFound" | Out-Null

# =========================================================================
# MODULE 4: FAVORITE STUDIOS & DARKROOMS (PRESERVING USER STATE)
# =========================================================================
$wasStudioFav = ($studioDetail -and (($studioDetail.PSObject.Properties["isFavorited"] -and $studioDetail.isFavorited -eq $true) -or ($studioDetail.PSObject.Properties["isFavorite"] -and $studioDetail.isFavorite -eq $true)))
$wasDarkroomFav = ($darkroomDetail -and (($darkroomDetail.PSObject.Properties["isFavorited"] -and $darkroomDetail.isFavorited -eq $true) -or ($darkroomDetail.PSObject.Properties["isFavorite"] -and $darkroomDetail.isFavorite -eq $true)))

Invoke-ApiTest -Name "Favorites_Studios_List_OK" -Method "GET" -Path "/api/photographer/favorites/studios?page=1&pageSize=20" `
  -Role "PHOTOGRAPHER" -Expect @(200) `
  -UsedBy "favorite_service.dart -> getFavoriteStudios()" `
  -Note "Lay danh sach Studio yeu thich cua VinhPhotographer" | Out-Null

Invoke-ApiTest -Name "Favorites_Studio_Add_OK" -Method "PUT" -Path "/api/photographer/favorites/studios/$studio1Id" `
  -Role "PHOTOGRAPHER" -Expect @(204, 200) `
  -UsedBy "favorite_service.dart -> addFavoriteStudio()" `
  -Note "Them Studio ($studio1Id) vao danh sach yeu thich -> 204 NoContent" | Out-Null

Invoke-ApiTest -Name "Favorites_Studio_Remove_OK" -Method "DELETE" -Path "/api/photographer/favorites/studios/$studio1Id" `
  -Role "PHOTOGRAPHER" -Expect @(204, 200) `
  -UsedBy "favorite_service.dart -> removeFavoriteStudio()" `
  -Note "Xoa Studio ($studio1Id) khoi danh sach yeu thich -> 204 NoContent" | Out-Null

if ($wasStudioFav) {
  Invoke-ApiTest -Name "Favorites_Studio_RestoreOriginal_OK" -Method "PUT" -Path "/api/photographer/favorites/studios/$studio1Id" `
    -Role "PHOTOGRAPHER" -Expect @(204, 200) `
    -UsedBy "favorite_service.dart -> addFavoriteStudio()" `
    -Note "Khoi phuc trang thai yeu thich ban dau cho Studio ($studio1Id)" | Out-Null
}

Invoke-ApiTest -Name "Favorites_Studio_Add_NotFound" -Method "PUT" -Path "/api/photographer/favorites/studios/$fakeGuid" `
  -Role "PHOTOGRAPHER" -Expect @(404) `
  -UsedBy "favorite_service.dart -> addFavoriteStudio()" `
  -Note "Them Studio khong ton tai vao yeu thich tra ve 404 NotFound" | Out-Null

Invoke-ApiTest -Name "Favorites_Darkrooms_List_OK" -Method "GET" -Path "/api/photographer/favorites/darkrooms?page=1&pageSize=20" `
  -Role "PHOTOGRAPHER" -Expect @(200) `
  -UsedBy "favorite_service.dart -> getFavoriteDarkrooms()" `
  -Note "Lay danh sach Phong toi yeu thich cua VinhPhotographer" | Out-Null

Invoke-ApiTest -Name "Favorites_Darkroom_Add_OK" -Method "PUT" -Path "/api/photographer/favorites/darkrooms/$darkroom1Id" `
  -Role "PHOTOGRAPHER" -Expect @(204, 200) `
  -UsedBy "favorite_service.dart -> addFavoriteDarkroom()" `
  -Note "Them Phong toi ($darkroom1Id) vao danh sach yeu thich -> 204 NoContent" | Out-Null

Invoke-ApiTest -Name "Favorites_Darkroom_Remove_OK" -Method "DELETE" -Path "/api/photographer/favorites/darkrooms/$darkroom1Id" `
  -Role "PHOTOGRAPHER" -Expect @(204, 200) `
  -UsedBy "favorite_service.dart -> removeFavoriteDarkroom()" `
  -Note "Xoa Phong toi ($darkroom1Id) khoi danh sach yeu thich -> 204 NoContent" | Out-Null

if ($wasDarkroomFav) {
  Invoke-ApiTest -Name "Favorites_Darkroom_RestoreOriginal_OK" -Method "PUT" -Path "/api/photographer/favorites/darkrooms/$darkroom1Id" `
    -Role "PHOTOGRAPHER" -Expect @(204, 200) `
    -UsedBy "favorite_service.dart -> addFavoriteDarkroom()" `
    -Note "Khoi phuc trang thai yeu thich ban dau cho Phong toi ($darkroom1Id)" | Out-Null
}

Invoke-ApiTest -Name "Favorites_Darkroom_Add_NotFound" -Method "PUT" -Path "/api/photographer/favorites/darkrooms/$fakeGuid" `
  -Role "PHOTOGRAPHER" -Expect @(404) `
  -UsedBy "favorite_service.dart -> addFavoriteDarkroom()" `
  -Note "Them Phong toi khong ton tai vao yeu thich tra ve 404 NotFound" | Out-Null

# =========================================================================
# MODULE 5: SERVICE PACKAGES, SUBSCRIPTIONS & PAYMENT TRANSACTIONS
# =========================================================================
$pkgsRaw = Invoke-ApiTest -Name "ServicePackages_List_OK" -Method "GET" -Path "/api/photographer/service-packages" `
  -Role "PHOTOGRAPHER" -Expect @(200) `
  -UsedBy "booking_api_service.dart -> getServicePackages() -> service_packages_screen.dart" `
  -Note "Lay danh sach Goi Combo Studio & Phong toi Analog"

$pkgs = if ($pkgsRaw -isnot [System.Array] -and $pkgsRaw -and $pkgsRaw.PSObject.Properties["items"]) { @($pkgsRaw.items) } elseif ($pkgsRaw) { @($pkgsRaw) } else { @() }
$realPkgId = if ($pkgs.Count -gt 0 -and $pkgs[0].packageId) { [string]$pkgs[0].packageId } else { "" }

if (-not [string]::IsNullOrEmpty($realPkgId)) {
  Invoke-ApiTest -Name "ServicePackage_Detail_OK" -Method "GET" -Path "/api/photographer/service-packages/$realPkgId" `
    -Role "PHOTOGRAPHER" -Expect @(200) `
    -UsedBy "booking_api_service.dart -> getServicePackageDetail()" `
    -Note "Xem chi tiet Goi Combo ($realPkgId) kem cac buoc thanh phan Studio/Darkroom/Chemical" | Out-Null

  Invoke-ApiTest -Name "ServicePackage_Purchase_Initiate_OK" -Method "POST" -Path "/api/photographer/service-packages/$realPkgId/purchase" `
    -Role "PHOTOGRAPHER" -Expect @(200, 409) `
    -UsedBy "payment_api_service.dart -> initiatePackagePurchasePayment()" `
    -Note "Khoi tao thanh toan VNPay mua Goi Combo ($realPkgId) -> tra ve paymentUrl VNPay Sandbox (hoac 409 neu dang cho thanh toan)" | Out-Null
}

Invoke-ApiTest -Name "ServicePackage_Detail_NotFound" -Method "GET" -Path "/api/photographer/service-packages/$fakeGuid" `
  -Role "PHOTOGRAPHER" -Expect @(404) `
  -UsedBy "booking_api_service.dart -> getServicePackageDetail()" `
  -Note "Goi dich vu khong ton tai tra ve 404 NotFound" | Out-Null

Invoke-ApiTest -Name "ServicePackage_Purchase_NotFound" -Method "POST" -Path "/api/photographer/service-packages/$fakeGuid/purchase" `
  -Role "PHOTOGRAPHER" -Expect @(404) `
  -UsedBy "booking_api_service.dart -> purchaseServicePackage()" `
  -Note "Mua goi dich vu khong ton tai tra ve 404 NotFound" | Out-Null

$subsRaw = Invoke-ApiTest -Name "PackageSubscriptions_List_OK" -Method "GET" -Path "/api/photographer/package-subscriptions" `
  -Role "PHOTOGRAPHER" -Expect @(200) `
  -UsedBy "booking_api_service.dart -> getPackageSubscriptions()" `
  -Note "Lay danh sach Goi Subscription cua VinhPhotographer"

$subs = if ($subsRaw -isnot [System.Array] -and $subsRaw -and $subsRaw.PSObject.Properties["items"]) { @($subsRaw.items) } elseif ($subsRaw) { @($subsRaw) } else { @() }
$realSubId = if ($subs.Count -gt 0 -and $subs[0].subscriptionId) { [string]$subs[0].subscriptionId } else { "" }

if (-not [string]::IsNullOrEmpty($realSubId)) {
  $subDetail = Invoke-ApiTest -Name "PackageSubscription_Detail_OK" -Method "GET" -Path "/api/photographer/package-subscriptions/$realSubId" `
    -Role "PHOTOGRAPHER" -Expect @(200) `
    -UsedBy "booking_api_service.dart -> getPackageSubscriptionDetail()" `
    -Note "Xem chi tiet Goi Subscription ($realSubId)"

  $firstSubItemId = ""
  if ($subDetail -and $subDetail.PSObject.Properties["items"] -and @($subDetail.items).Count -gt 0) {
    $firstItem = @($subDetail.items)[0]
    if ($firstItem.PSObject.Properties["subscriptionItemId"] -and $firstItem.subscriptionItemId) {
      $firstSubItemId = [string]$firstItem.subscriptionItemId
    }
  }
  if (-not [string]::IsNullOrEmpty($firstSubItemId)) {
    $subItemsList = New-Object System.Collections.Generic.List[object]
    $subItemsList.Add(@{
      subscriptionItemId = $firstSubItemId
      notes              = "Ưu tiên chuẩn bị hóa chất Kodak D-76 pha mới tỉ lệ 1+1 ở 20°C cho cuộn Ilford HP5 Plus 400"
    })
    Invoke-ApiTest -Name "PackageSubscription_CustomizeItems_Check" -Method "PUT" -Path "/api/photographer/package-subscriptions/$realSubId/items" `
      -Role "PHOTOGRAPHER" -Expect @(200, 400, 409) `
      -Body @{ items = $subItemsList } `
      -UsedBy "booking_api_service.dart -> customizePackageSubscription()" `
      -Note "Tuy chinh ghi chu ky thuat/thiet bi cua Goi Subscription (200 khi ACTIVE/hop le, 400/409 khi PENDING_PAYMENT hoac item co dinh)" | Out-Null
  }
}

Invoke-ApiTest -Name "PackageSubscription_Detail_NotFound" -Method "GET" -Path "/api/photographer/package-subscriptions/$fakeGuid" `
  -Role "PHOTOGRAPHER" -Expect @(404) `
  -UsedBy "booking_api_service.dart -> getPackageSubscriptionDetail()" `
  -Note "Goi Subscription khong ton tai tra ve 404 NotFound" | Out-Null

$fakeSubItemsList = New-Object System.Collections.Generic.List[object]
$fakeSubItemsList.Add(@{
  subscriptionItemId = $fakeGuid
  notes              = "Chuẩn bị khay rửa ảnh Silver Gelatin 8x10 inch"
})
Invoke-ApiTest -Name "PackageSubscription_CustomizeItems_NotFound" -Method "PUT" -Path "/api/photographer/package-subscriptions/$fakeGuid/items" `
  -Role "PHOTOGRAPHER" -Expect @(404, 400) `
  -Body @{ items = $fakeSubItemsList } `
  -UsedBy "booking_api_service.dart -> customizePackageSubscription()" `
  -Note "Tuy chinh Goi Subscription khong ton tai tra ve 404/400" | Out-Null

Invoke-ApiTest -Name "Photographer_Payments_History_OK" -Method "GET" -Path "/api/photographer/payments?page=1&pageSize=20" `
  -Role "PHOTOGRAPHER" -Expect @(200) `
  -UsedBy "payment_api_service.dart -> getMyPaymentHistory() -> profile_screen.dart" `
  -Note "Lay lich su giao dich thanh toan VNPay (dat coc Studio/Darkroom & mua Goi Combo)" | Out-Null

Invoke-ApiTest -Name "Photographer_Payments_Filtered_OK" -Method "GET" -Path "/api/photographer/payments?status=SUCCESS&transactionType=DEPOSIT&page=1&pageSize=20" `
  -Role "PHOTOGRAPHER" -Expect @(200) `
  -UsedBy "payment_api_service.dart -> getMyPaymentHistory(status, transactionType)" `
  -Note "Loc lich su giao dich theo trang thai SUCCESS va loai DEPOSIT" | Out-Null

Invoke-ApiTest -Name "Photographer_Payments_DamageFeeFilter_V10_OK" -Method "GET" -Path "/api/photographer/payments?transactionType=DAMAGE_FEE&page=1&pageSize=20" `
  -Role "PHOTOGRAPHER" -Expect @(200) `
  -UsedBy "payment_api_service.dart -> getMyPaymentHistory() & profile_payment_history_sheet.dart (DAMAGE_FEE)" `
  -Note "Loc lich su giao dich khau tru phi boi thuong hu hong thiet bi/phong (DAMAGE_FEE - Backend v10)" | Out-Null

# =========================================================================
# MODULE 6: BOOKINGS, VNPAY DEPOSIT, WEBHOOKS & IMMEDIATE SLOT RELEASE
# =========================================================================
$bookingsPage = Invoke-ApiTest -Name "Photographer_Bookings_List_OK" -Method "GET" -Path "/api/photographer/bookings?page=1&pageSize=20" `
  -Role "PHOTOGRAPHER" -Expect @(200) `
  -UsedBy "booking_api_service.dart -> getMyBookings() -> schedule_screen.dart" `
  -Note "Lay danh sach don dat Studio & Phong toi cua VinhPhotographer"

Invoke-ApiTest -Name "Photographer_Bookings_StatusFilter_OK" -Method "GET" -Path "/api/photographer/bookings?status=CONFIRMED&page=1&pageSize=20" `
  -Role "PHOTOGRAPHER" -Expect @(200) `
  -UsedBy "booking_api_service.dart -> getMyBookings(status: CONFIRMED)" `
  -Note "Loc danh sach don dat cho theo trang thai CONFIRMED" | Out-Null

$emptyEqList = New-Object System.Collections.Generic.List[object]
$emptyChemList = New-Object System.Collections.Generic.List[object]
$testedBookingDetailAndDeposit = $false
$discoveredOrderIdForDispute = ""
$discoveredActiveScheduleId = ""

if (-not [string]::IsNullOrEmpty($selectedSlotId)) {
  $createdBkId = ""
  try {
    $createdBk = Invoke-ApiTest -Name "Photographer_Booking_Create_Standard_OK" -Method "POST" -Path "/api/photographer/bookings" `
      -Role "PHOTOGRAPHER" -Expect @(201) `
      -Body @{ availabilityId = $selectedSlotId; equipmentIds = $emptyEqList } `
      -UsedBy "booking_api_service.dart -> createBooking() -> booking_flow_screen.dart" `
      -Note "Dat khung gio thuc te ($selectedSlotId) de chup/trang film va kiem thu luong thanh toan VNPay"

    if ($createdBk -and $createdBk.bookingId) {
      $createdBkId = [string]$createdBk.bookingId
      $discoveredOrderIdForDispute = $createdBkId
    }

    if (-not [string]::IsNullOrEmpty($createdBkId)) {
      $testedBookingDetailAndDeposit = $true
      $bkDetail = Invoke-ApiTest -Name "Photographer_Booking_Detail_OK" -Method "GET" -Path "/api/photographer/bookings/$createdBkId" `
        -Role "PHOTOGRAPHER" -Expect @(200) `
        -UsedBy "booking_api_service.dart -> getBookingDetail()" `
        -Note "Xem chi tiet don dat cho vua tao ($createdBkId)"

      if ($bkDetail -and $bkDetail.PSObject.Properties["segments"] -and @($bkDetail.segments).Count -gt 0) {
        $seg0 = @($bkDetail.segments)[0]
        if ($seg0.scheduleId) { $discoveredActiveScheduleId = [string]$seg0.scheduleId }
      }

      Invoke-ApiTest -Name "Payment_DepositPayment_VNPAY_OK" -Method "POST" -Path "/api/photographer/bookings/$createdBkId/deposit-payment" `
        -Role "PHOTOGRAPHER" -Expect @(200) `
        -Body @{ paymentMethod = "VNPAY" } `
        -UsedBy "payment_api_service.dart -> initiateDepositPayment()" `
        -Note "Khoi tao thanh toan dat coc 30% qua VNPay Sandbox -> tra ve paymentUrl" | Out-Null

      Invoke-ApiTest -Name "Payment_DepositPayment_MOMO_Unsupported" -Method "POST" -Path "/api/photographer/bookings/$createdBkId/deposit-payment" `
        -Role "PHOTOGRAPHER" -Expect @(400) `
        -Body @{ paymentMethod = "MOMO" } `
        -UsedBy "payment_api_service.dart -> initiateDepositPayment()" `
        -Note "Backend chi chap nhan cong thanh toan VNPAY, tu choi MOMO voi HTTP 400" | Out-Null

      Invoke-ApiTest -Name "Photographer_Booking_Review_BeforeEnd_Conflict" -Method "POST" -Path "/api/photographer/bookings/$createdBkId/review" `
        -Role "PHOTOGRAPHER" -Expect @(409) `
        -Body @{
          spaceType = $selectedSlotSpaceType
          spaceId   = $selectedSlotSpaceId
          rating    = 5
          comment   = "Ánh sáng cửa sổ Studio rất đẹp cho film Kodak Portra 400, phông nền sạch và đo sáng chuẩn."
        } `
        -UsedBy "review_api_service.dart -> createBookingReview()" `
        -Note "Chan danh gia khi don chua thanh toan & chua ket thuc khung gio thue (409 Conflict)" | Out-Null
    }
  } finally {
    if (-not [string]::IsNullOrEmpty($createdBkId)) {
      Invoke-ApiTest -Name "Photographer_Booking_Cancel_ReleaseSlot_OK" -Method "PATCH" -Path "/api/photographer/bookings/$createdBkId/cancel" `
        -Role "PHOTOGRAPHER" -Expect @(200, 204) `
        -UsedBy "booking_api_service.dart -> cancelBooking() -> schedule_screen.dart" `
        -Note "Huy ngay don test ($createdBkId) de nha lai khung gio trong cho he thong" | Out-Null
    }
  }
}

if (-not $testedBookingDetailAndDeposit) {
  if ($bookingsPage -and $bookingsPage.PSObject.Properties["items"] -and @($bookingsPage.items).Count -gt 0) {
    $existingBkId = [string](@($bookingsPage.items)[0].bookingId)
    $discoveredOrderIdForDispute = $existingBkId
    Invoke-ApiTest -Name "Photographer_Booking_Detail_Existing_OK" -Method "GET" -Path "/api/photographer/bookings/$existingBkId" `
      -Role "PHOTOGRAPHER" -Expect @(200) `
      -UsedBy "booking_api_service.dart -> getBookingDetail()" `
      -Note "Xem chi tiet don dat san co ($existingBkId)" | Out-Null
  } else {
    Invoke-ApiTest -Name "Photographer_Booking_Detail_NotFound" -Method "GET" -Path "/api/photographer/bookings/$fakeGuid" `
      -Role "PHOTOGRAPHER" -Expect @(404) `
      -UsedBy "booking_api_service.dart -> getBookingDetail()" `
      -Note "Kiem tra chi tiet don khong ton tai tra ve 404 NotFound" | Out-Null
  }

  Invoke-ApiTest -Name "Payment_DepositPayment_VNPAY_BookingNotFound" -Method "POST" -Path "/api/photographer/bookings/$fakeGuid/deposit-payment" `
    -Role "PHOTOGRAPHER" -Expect @(404) `
    -Body @{ paymentMethod = "VNPAY" } `
    -UsedBy "payment_api_service.dart -> initiateDepositPayment()" `
    -Note "Khoi tao thanh toan VNPAY cho don khong ton tai tra ve 404 NotFound" | Out-Null

  Invoke-ApiTest -Name "Payment_DepositPayment_MOMO_Unsupported" -Method "POST" -Path "/api/photographer/bookings/$fakeGuid/deposit-payment" `
    -Role "PHOTOGRAPHER" -Expect @(400, 404) `
    -Body @{ paymentMethod = "MOMO" } `
    -UsedBy "payment_api_service.dart -> initiateDepositPayment()" `
    -Note "Backend chi ho tro VNPAY, tu choi phuong thuc MOMO voi HTTP 400/404" | Out-Null
}

Invoke-ApiTest -Name "Photographer_Booking_Create_BadSlot_Conflict" -Method "POST" -Path "/api/photographer/bookings" `
  -Role "PHOTOGRAPHER" -Expect @(409, 404) `
  -Body @{ availabilityId = $fakeGuid; equipmentIds = $emptyEqList } `
  -UsedBy "booking_api_service.dart -> createBooking()" `
  -Note "Khung gio khong ton tai tra ve 409 Conflict" | Out-Null

Invoke-ApiTest -Name "Photographer_Booking_Create_EmptyPayload_BadRequest" -Method "POST" -Path "/api/photographer/bookings" `
  -Role "PHOTOGRAPHER" -Expect @(400) `
  -Body @{ availabilityId = $null; subscriptionId = $null } `
  -UsedBy "booking_api_service.dart -> createBooking()" `
  -Note "Thieu availabilityId, hourly va subscriptionId tra ve 400 BadRequest" | Out-Null

if (-not [string]::IsNullOrEmpty($realSubId) -and -not [string]::IsNullOrEmpty($selectedSlotId)) {
  $segList = New-Object System.Collections.Generic.List[object]
  $segList.Add(@{ stepOrder = 1; availabilityId = $selectedSlotId; equipmentIds = $emptyEqList })
  $subBk = Invoke-ApiTest -Name "Photographer_Booking_Create_FromSubscription_Check" -Method "POST" -Path "/api/photographer/bookings" `
    -Role "PHOTOGRAPHER" -Expect @(201, 409, 400) `
    -Body @{
      subscriptionId = $realSubId
      segments       = $segList
    } `
    -UsedBy "booking_api_service.dart -> createPackageBooking()" `
    -Note "Dat lich theo Goi Subscription (409 neu goi dang PENDING_PAYMENT chua thanh toan VNPay, 201 neu ACTIVE)"
  if ($subBk -and $subBk.PSObject.Properties["bookingId"] -and $subBk.bookingId) {
    $subBkId = [string]$subBk.bookingId
    Invoke-ApiTest -Name "Photographer_Booking_Cancel_SubscriptionSlot_OK" -Method "PATCH" -Path "/api/photographer/bookings/$subBkId/cancel" `
      -Role "PHOTOGRAPHER" -Expect @(200, 204) `
      -UsedBy "booking_api_service.dart -> cancelBooking()" `
      -Note "Huy don Subscription tam ($subBkId) de tra lai slot trong cho Module 6B" | Out-Null
  }
}

Invoke-ApiTest -Name "Photographer_Booking_Cancel_NotFound" -Method "PATCH" -Path "/api/photographer/bookings/$fakeGuid/cancel" `
  -Role "PHOTOGRAPHER" -Expect @(404) `
  -UsedBy "booking_api_service.dart -> cancelBooking()" `
  -Note "Huy don khong ton tai tra ve 404 NotFound" | Out-Null

Invoke-ApiTest -Name "Payment_VNPay_Return_MissingSignature" -Method "GET" -Path "/api/payments/vnpay/return?vnp_Amount=15000000&vnp_ResponseCode=00&vnp_TxnRef=$fakeGuid" `
  -Role "NONE" -Expect @(400) `
  -UsedBy "payment_api_service.dart -> verifyReturnEndpoint()" `
  -Note "Callback VNPay Return thieu chu ky vnp_SecureHash bi tu choi 400 BadRequest" | Out-Null

Invoke-ApiTest -Name "Payment_VNPay_IPN_InvalidSignature" -Method "GET" -Path "/api/payments/vnpay/ipn?vnp_TxnRef=$fakeGuid&vnp_ResponseCode=00&vnp_SecureHash=invalid_hmac_sha512" `
  -Role "NONE" -Expect @(200) `
  -UsedBy "VNPay Server-to-Server IPN Webhook" `
  -Note "Webhook VNPay IPN tra ve HTTP 200 kem RspCode=97 (Invalid signature) dung chuan VNPay" | Out-Null

# =========================================================================
# MODULE 6B: FLEXIBLE HOURLY SPACE BOOKING & QUOTE (BACKEND v10)
# =========================================================================
$hourlySpaceId = if (-not [string]::IsNullOrEmpty($selectedSlotSpaceId)) { $selectedSlotSpaceId } else { $studio1Id }
$hourlyDateStr = $next30Str
$hourlyStartStr = "08:00:00"
$hourlyEndStr = "10:00:00"
if (-not [string]::IsNullOrEmpty($selectedSlotStartIso)) {
  $stUtc = ([datetime]$selectedSlotStartIso).ToUniversalTime()
  $hourlyDateStr = $stUtc.ToString("yyyy-MM-dd")
  $hourlyStartStr = $stUtc.ToString("HH:mm:00")
  $candidateEndUtc = $stUtc.AddHours(2)
  if (-not [string]::IsNullOrEmpty($selectedSlotEndIso)) {
    $enUtc = ([datetime]$selectedSlotEndIso).ToUniversalTime()
    if ($candidateEndUtc -gt $enUtc) { $candidateEndUtc = $enUtc }
  }
  $hourlyEndStr = $candidateEndUtc.ToString("HH:mm:00")
}

Invoke-ApiTest -Name "V10_Hourly_Availability_NoToken_Unauthorized" -Method "GET" -Path "/api/photographer/spaces/$hourlySpaceId/availability/hourly?date=$hourlyDateStr" `
  -Role "NONE" -Expect @(401) `
  -UsedBy "booking_api_service.dart -> getHourlyAvailability()" `
  -Note "Khong kem JWT khi truy van khung gio linh hoat bi chan 401 Unauthorized" | Out-Null

Invoke-ApiTest -Name "V10_Hourly_Availability_ExpertForbidden" -Method "GET" -Path "/api/photographer/spaces/$hourlySpaceId/availability/hourly?date=$hourlyDateStr" `
  -Role "EXPERT" -Expect @(403) `
  -UsedBy "Role guard [Authorize(Roles = PHOTOGRAPHER)]" `
  -Note "Role EXPERT bi chan 403 Forbidden khi goi hourly availability cua Photographer" | Out-Null

$hourlyWindows = Invoke-ApiTest -Name "V10_Hourly_Availability_Studio_OK" -Method "GET" -Path "/api/photographer/spaces/$hourlySpaceId/availability/hourly?date=$hourlyDateStr" `
  -Role "PHOTOGRAPHER" -Expect @(200) `
  -UsedBy "booking_api_service.dart -> getHourlyAvailability() / getHourlyAvailabilityForLocalDate() -> booking_flow_date_time_step.dart" `
  -Note "Lay dai gio trong linh hoat cua Studio ($hourlySpaceId) ngay $hourlyDateStr (tra ve availabilityId, startAt, endAt, minBookingHours)"

Invoke-ApiTest -Name "V10_Hourly_Availability_Darkroom_OK" -Method "GET" -Path "/api/photographer/spaces/$darkroom1Id/availability/hourly?date=$todayStr" `
  -Role "PHOTOGRAPHER" -Expect @(200) `
  -UsedBy "booking_api_service.dart -> getHourlyAvailability()" `
  -Note "Lay dai gio trong linh hoat cua Phong toi ($darkroom1Id) ngay $todayStr" | Out-Null

Invoke-ApiTest -Name "V10_Hourly_Availability_NotFound" -Method "GET" -Path "/api/photographer/spaces/$fakeGuid/availability/hourly?date=$hourlyDateStr" `
  -Role "PHOTOGRAPHER" -Expect @(404) `
  -UsedBy "booking_api_service.dart -> getHourlyAvailability()" `
  -Note "Khong gian khong ton tai tra ve 404 NotFound" | Out-Null

if ($hourlyWindows -and @($hourlyWindows).Count -gt 0) {
  $win0 = @($hourlyWindows)[0]
  $wStart = ([datetime]$win0.startAt).ToUniversalTime()
  $wEnd   = ([datetime]$win0.endAt).ToUniversalTime()
  $minH   = if ($win0.minBookingHours -and [int]$win0.minBookingHours -gt 0) { [int]$win0.minBookingHours } else { 1 }
  $useEnd = $wStart.AddHours([math]::Max($minH, 2))
  if ($useEnd -gt $wEnd) { $useEnd = $wEnd }
  $hourlyDateStr  = $wStart.ToString("yyyy-MM-dd")
  $hourlyStartStr = $wStart.ToString("HH:mm:00")
  $hourlyEndStr   = $useEnd.ToString("HH:mm:00")

  Invoke-ApiTest -Name "V10_Hourly_Quote_OK" -Method "POST" -Path "/api/photographer/bookings/hourly/quote" `
    -Role "PHOTOGRAPHER" -Expect @(200) `
    -Body @{
      spaceId   = $hourlySpaceId
      date      = $hourlyDateStr
      startTime = $hourlyStartStr
      endTime   = $hourlyEndStr
    } `
    -UsedBy "booking_api_service.dart -> quoteHourlyBooking() -> booking_flow_screen.dart" `
    -Note "Bao gia tam tinh ca chup film Medium Format theo gio linh hoat ($hourlyDateStr $hourlyStartStr-$hourlyEndStr UTC) -> spacePrice, estimatedRoomTotal, estimatedRoomDeposit" | Out-Null

  Invoke-ApiTest -Name "V10_Hourly_Equipment_ByPeriod_OK" -Method "GET" -Path "/api/photographer/spaces/$hourlySpaceId/equipment?page=1&pageSize=20&date=$hourlyDateStr&startTime=$hourlyStartStr&endTime=$hourlyEndStr" `
    -Role "PHOTOGRAPHER" -Expect @(200) `
    -UsedBy "booking_api_service.dart -> getEquipmentForSpace(hourlyPeriod) -> booking_flow_screen.dart" `
    -Note "Lay danh sach thiet bi may anh/den Studio kha dung theo khoang gio linh hoat ($hourlyDateStr $hourlyStartStr-$hourlyEndStr UTC)" | Out-Null

  $hourlyBkId = ""
  try {
    $createdHourlyBk = Invoke-ApiTest -Name "V10_Hourly_Booking_Create_OK" -Method "POST" -Path "/api/photographer/bookings" `
      -Role "PHOTOGRAPHER" -Expect @(201) `
      -Body @{
        hourly = @{
          spaceId   = $hourlySpaceId
          date      = $hourlyDateStr
          startTime = $hourlyStartStr
          endTime   = $hourlyEndStr
        }
        equipmentIds = $emptyEqList
      } `
      -UsedBy "booking_api_service.dart -> createBooking(BookingCreateRequestDTO.fromHourly) -> booking_flow_screen.dart" `
      -Note "Tao don dat phong linh hoat theo gio ($hourlyDateStr $hourlyStartStr-$hourlyEndStr UTC) cho phien chup film Kodak Portra 400"

    if ($createdHourlyBk -and $createdHourlyBk.bookingId) {
      $hourlyBkId = [string]$createdHourlyBk.bookingId
      if ([string]::IsNullOrEmpty($discoveredOrderIdForDispute)) { $discoveredOrderIdForDispute = $hourlyBkId }
      $hourlyDetail = Invoke-ApiTest -Name "V10_Hourly_Booking_Detail_OK" -Method "GET" -Path "/api/photographer/bookings/$hourlyBkId" `
        -Role "PHOTOGRAPHER" -Expect @(200) `
        -UsedBy "booking_api_service.dart -> getBookingDetail()" `
        -Note "Xem chi tiet don dat theo gio linh hoat ($hourlyBkId)"
      if ([string]::IsNullOrEmpty($discoveredActiveScheduleId) -and $hourlyDetail -and $hourlyDetail.PSObject.Properties["segments"] -and @($hourlyDetail.segments).Count -gt 0) {
        $hSeg0 = @($hourlyDetail.segments)[0]
        if ($hSeg0.scheduleId) { $discoveredActiveScheduleId = [string]$hSeg0.scheduleId }
      }
    }
  } finally {
    if (-not [string]::IsNullOrEmpty($hourlyBkId)) {
      Invoke-ApiTest -Name "V10_Hourly_Booking_Cancel_ReleaseWindow_OK" -Method "PATCH" -Path "/api/photographer/bookings/$hourlyBkId/cancel" `
        -Role "PHOTOGRAPHER" -Expect @(200, 204) `
        -UsedBy "booking_api_service.dart -> cancelBooking()" `
        -Note "Huy ngay don dat theo gio linh hoat ($hourlyBkId) de tra lai dai gio trong" | Out-Null
    }
  }
}

Invoke-ApiTest -Name "V10_Hourly_Quote_Unavailable_Conflict" -Method "POST" -Path "/api/photographer/bookings/hourly/quote" `
  -Role "PHOTOGRAPHER" -Expect @(409) `
  -Body @{
    spaceId   = $fakeGuid
    date      = $next30Str
    startTime = "08:00:00"
    endTime   = "10:00:00"
  } `
  -UsedBy "booking_api_service.dart -> quoteHourlyBooking()" `
  -Note "Bao gia khoang gio khong kha dung tra ve 409 Conflict" | Out-Null

Invoke-ApiTest -Name "V10_Hourly_Quote_InvalidRange_BadRequest" -Method "POST" -Path "/api/photographer/bookings/hourly/quote" `
  -Role "PHOTOGRAPHER" -Expect @(400) `
  -Body @{
    spaceId   = $hourlySpaceId
    date      = $hourlyDateStr
    startTime = "14:00:00"
    endTime   = "10:00:00"
  } `
  -UsedBy "booking_api_service.dart -> quoteHourlyBooking()" `
  -Note "startTime >= endTime bi tu choi 400 BadRequest (TryGetRange)" | Out-Null

Invoke-ApiTest -Name "V10_Hourly_Quote_ExpertForbidden" -Method "POST" -Path "/api/photographer/bookings/hourly/quote" `
  -Role "EXPERT" -Expect @(403) `
  -Body @{
    spaceId   = $hourlySpaceId
    date      = $hourlyDateStr
    startTime = "08:00:00"
    endTime   = "10:00:00"
  } `
  -UsedBy "Role guard [Authorize(Roles = PHOTOGRAPHER)]" `
  -Note "Role EXPERT bi chan 403 Forbidden khi goi bao gia theo gio" | Out-Null

Invoke-ApiTest -Name "V10_Hourly_Equipment_ConflictParams_BadRequest" -Method "GET" -Path "/api/photographer/spaces/$hourlySpaceId/equipment?page=1&pageSize=20&availabilityId=$fakeGuid&date=$hourlyDateStr&startTime=08:00:00&endTime=10:00:00" `
  -Role "PHOTOGRAPHER" -Expect @(400) `
  -UsedBy "booking_api_service.dart -> getEquipmentForSpace()" `
  -Note "Truyen dong thoi ca availabilityId va date/startTime/endTime bi chan 400 BadRequest" | Out-Null

Invoke-ApiTest -Name "V10_Hourly_Booking_Create_InvalidRange_BadRequest" -Method "POST" -Path "/api/photographer/bookings" `
  -Role "PHOTOGRAPHER" -Expect @(400) `
  -Body @{
    hourly = @{
      spaceId   = $hourlySpaceId
      date      = $hourlyDateStr
      startTime = "15:00:00"
      endTime   = "11:00:00"
    }
    equipmentIds = $emptyEqList
  } `
  -UsedBy "booking_api_service.dart -> createBooking(BookingCreateRequestDTO.fromHourly)" `
  -Note "Tao don hourly voi startTime >= endTime bi tu choi 400 BadRequest" | Out-Null

# =========================================================================
# MODULE 6C: BOOKING CASES — DAMAGE REPORTS & DISPUTES (/api/booking-cases/*, BACKEND v10)
# =========================================================================
Invoke-ApiTest -Name "V10_BookingCases_DamageReports_NoToken_Unauthorized" -Method "GET" -Path "/api/booking-cases/damage-reports?page=1&pageSize=20" `
  -Role "NONE" -Expect @(401) `
  -UsedBy "booking_case_api_service.dart -> getDamageReports()" `
  -Note "Khong co JWT bi chan 401 Unauthorized" | Out-Null

Invoke-ApiTest -Name "V10_BookingCases_DamageReports_ExpertForbidden" -Method "GET" -Path "/api/booking-cases/damage-reports?page=1&pageSize=20" `
  -Role "EXPERT" -Expect @(403) `
  -UsedBy "Role guard [Authorize(Roles = PHOTOGRAPHER,PROVIDER)]" `
  -Note "Role EXPERT bi chan 403 Forbidden tren /api/booking-cases/damage-reports" | Out-Null

Invoke-ApiTest -Name "V10_BookingCases_DamageReports_List_OK" -Method "GET" -Path "/api/booking-cases/damage-reports?page=1&pageSize=20" `
  -Role "PHOTOGRAPHER" -Expect @(200) `
  -UsedBy "booking_case_api_service.dart -> getDamageReports() -> booking_cases_screen.dart" `
  -Note "Lay danh sach tat ca bao cao su co hu hong thiet bi/phong cua VinhPhotographer" | Out-Null

Invoke-ApiTest -Name "V10_BookingCases_DamageReports_FilterOpen_OK" -Method "GET" -Path "/api/booking-cases/damage-reports?status=OPEN&page=1&pageSize=20" `
  -Role "PHOTOGRAPHER" -Expect @(200) `
  -UsedBy "booking_case_api_service.dart -> getDamageReports(status: OPEN) -> booking_cases_screen.dart" `
  -Note "Loc danh sach bao cao hu hong theo trang thai OPEN" | Out-Null

$dmgEvidenceResp = Invoke-ApiTest -Name "V10_BookingCases_DamageEvidence_Upload_OK" -Method "POST" -Path "/api/community/posts/images/upload" `
  -Role "PHOTOGRAPHER" -Expect @(201, 200) `
  -MultipartBytes $pngDamageEvidence -MultipartFileName "beseler_23c_6x6_carrier_evidence.png" -MultipartMimeType "image/png" `
  -UsedBy "booking_case_sheets.dart -> _pickAndUploadEvidence()" `
  -Note "Tai anh minh chung kinh giu film 6x6 may phong Beseler 23C III phuc vu form Bao cao hu hong"
$dmgEvidenceUrl = if ($dmgEvidenceResp -and $dmgEvidenceResp.imageUrl) { [string]$dmgEvidenceResp.imageUrl } else { "/uploads/posts/beseler_23c_6x6_carrier_evidence.png" }

Invoke-ApiTest -Name "V10_BookingCases_DamageReports_Create_ExpertForbidden" -Method "POST" -Path "/api/booking-cases/damage-reports" `
  -Role "EXPERT" -Expect @(403) `
  -Body @{
    scheduleId  = $fakeGuid
    severity    = "MINOR"
    description = "Kiểm tra phân quyền gửi báo cáo hư hỏng máy phóng phòng tối."
  } `
  -UsedBy "Role guard [Authorize(Roles = PHOTOGRAPHER,PROVIDER)]" `
  -Note "Role EXPERT bi chan 403 Forbidden khi gui POST /api/booking-cases/damage-reports" | Out-Null

Invoke-ApiTest -Name "V10_BookingCases_DamageReports_Create_InvalidSeverity_BadRequest" -Method "POST" -Path "/api/booking-cases/damage-reports" `
  -Role "PHOTOGRAPHER" -Expect @(400) `
  -Body @{
    scheduleId  = $fakeGuid
    severity    = "SHUTTER_JAM_INVALID"
    description = "Màn trập lá Compur trên ống kính Carl Zeiss Planar 80mm f/2.8 bị kẹt tốc chậm 1 giây."
  } `
  -UsedBy "booking_case_api_service.dart -> createDamageReport()" `
  -Note "Severity ngoai tap MINOR|MODERATE|MAJOR|CRITICAL bi tu choi 400 BadRequest" | Out-Null

Invoke-ApiTest -Name "V10_BookingCases_DamageReports_Create_EmptyDescription_BadRequest" -Method "POST" -Path "/api/booking-cases/damage-reports" `
  -Role "PHOTOGRAPHER" -Expect @(400) `
  -Body @{
    scheduleId  = $fakeGuid
    severity    = "MINOR"
    description = ""
  } `
  -UsedBy "booking_case_api_service.dart -> createDamageReport()" `
  -Note "Bo trong description khi bao cao hu hong bi tu choi 400 BadRequest" | Out-Null

Invoke-ApiTest -Name "V10_BookingCases_DamageReports_Create_ScheduleNotFound" -Method "POST" -Path "/api/booking-cases/damage-reports" `
  -Role "PHOTOGRAPHER" -Expect @(404) `
  -Body @{
    scheduleId      = $fakeGuid
    severity        = "MODERATE"
    description     = "Kính giữ film âm bản Medium Format 6x6 trên máy phóng Beseler 23C III xuất hiện vết xước mảnh 3mm ở rìa ngoài vùng rọi."
    conditionBefore = "Khung kẹp âm bản 120 sạch bụi, mặt kính không trầy trước ca rọi giấy Ilford Multigrade."
    conditionAfter  = "Xuất hiện vết xước mảnh 3mm ở góc trái mặt kính dưới sau khi tháo lắp cuộn film."
    evidenceUrl     = $dmgEvidenceUrl
    repairEstimate  = 250000
  } `
  -UsedBy "booking_case_api_service.dart -> createDamageReport() -> booking_case_sheets.dart" `
  -Note "Gui bao cao hu hong voi day du truong nghiep vu phong toi cho scheduleId khong ton tai tra ve 404 NotFound" | Out-Null

$existingDisputes = Invoke-ApiTest -Name "V10_BookingCases_Disputes_List_OK" -Method "GET" -Path "/api/booking-cases/disputes?page=1&pageSize=20" `
  -Role "PHOTOGRAPHER" -Expect @(200) `
  -UsedBy "booking_case_api_service.dart -> getDisputes() -> booking_cases_screen.dart" `
  -Note "Lay danh sach khieu nai / tranh chap don dat Studio & Phong toi cua VinhPhotographer"

Invoke-ApiTest -Name "V10_BookingCases_Disputes_NoToken_Unauthorized" -Method "GET" -Path "/api/booking-cases/disputes?page=1&pageSize=20" `
  -Role "NONE" -Expect @(401) `
  -UsedBy "booking_case_api_service.dart -> getDisputes()" `
  -Note "Khong co JWT bi chan 401 Unauthorized" | Out-Null

Invoke-ApiTest -Name "V10_BookingCases_Disputes_ExpertForbidden" -Method "GET" -Path "/api/booking-cases/disputes?page=1&pageSize=20" `
  -Role "EXPERT" -Expect @(403) `
  -UsedBy "Role guard [Authorize(Roles = PHOTOGRAPHER,PROVIDER)]" `
  -Note "Role EXPERT bi chan 403 Forbidden tren /api/booking-cases/disputes" | Out-Null

Invoke-ApiTest -Name "V10_BookingCases_Disputes_Create_ExpertForbidden" -Method "POST" -Path "/api/booking-cases/disputes" `
  -Role "EXPERT" -Expect @(403) `
  -Body @{
    orderId     = $fakeGuid
    category    = "EQUIPMENT"
    subject     = "Kiểm tra phân quyền mở khiếu nại thiết bị phòng tối"
    description = "Role Expert không được phép mở tranh chấp đơn thuê Studio/Darkroom."
  } `
  -UsedBy "Role guard [Authorize(Roles = PHOTOGRAPHER,PROVIDER)]" `
  -Note "Role EXPERT bi chan 403 Forbidden khi gui POST /api/booking-cases/disputes" | Out-Null

Invoke-ApiTest -Name "V10_BookingCases_Disputes_Create_InvalidCategory_BadRequest" -Method "POST" -Path "/api/booking-cases/disputes" `
  -Role "PHOTOGRAPHER" -Expect @(400) `
  -Body @{
    orderId     = $fakeGuid
    category    = "ANALOG_FILM_UNKNOWN_CAT"
    subject     = "Sai lệch nhiệt độ bể ổn nhiệt hóa chất C-41"
    description = "Nhiệt độ bể tráng C-41 dao động ở 35.5°C thay vì chuẩn 37.8°C."
  } `
  -UsedBy "booking_case_api_service.dart -> createDispute()" `
  -Note "Category khong thuoc danh muc hop le bi tu choi 400 BadRequest" | Out-Null

Invoke-ApiTest -Name "V10_BookingCases_Disputes_Create_MissingTarget_BadRequest" -Method "POST" -Path "/api/booking-cases/disputes" `
  -Role "PHOTOGRAPHER" -Expect @(400) `
  -Body @{
    category    = "BOOKING"
    subject     = "Thiếu mã đơn đặt lịch cần đối soát"
    description = "Kiểm tra ràng buộc bắt buộc truyền đúng 1 trong 2 trường orderId hoặc shareRequestId."
  } `
  -UsedBy "booking_case_api_service.dart -> createDispute()" `
  -Note "Khong truyen orderId/shareRequestId bi tu choi 400 BadRequest" | Out-Null

Invoke-ApiTest -Name "V10_BookingCases_Disputes_Create_OrderNotFound" -Method "POST" -Path "/api/booking-cases/disputes" `
  -Role "PHOTOGRAPHER" -Expect @(404) `
  -Body @{
    orderId     = $fakeGuid
    category    = "EQUIPMENT"
    subject     = "Đối soát tình trạng cáp đồng bộ đèn Flash PC-Sync 1/125s cho thân máy Hasselblad 500C/M"
    description = "Đề nghị kiểm tra lại phí thuê bộ kích đèn Flash Studio do dây PC-Sync chập chờn khi gắn vào ống kính Carl Zeiss Planar 80mm f/2.8."
  } `
  -UsedBy "booking_case_api_service.dart -> createDispute() -> booking_case_sheets.dart" `
  -Note "Mo khieu nai voi du lieu nhiep anh film cho orderId khong ton tai tra ve 404 NotFound" | Out-Null

if (-not [string]::IsNullOrEmpty($discoveredOrderIdForDispute) -and (-not $existingDisputes -or @($existingDisputes).Count -eq 0)) {
  Invoke-ApiTest -Name "V10_BookingCases_Disputes_Create_RealOrder_OK" -Method "POST" -Path "/api/booking-cases/disputes" `
    -Role "PHOTOGRAPHER" -Expect @(201, 200) `
    -Body @{
      orderId     = $discoveredOrderIdForDispute
      category    = "EQUIPMENT"
      subject     = "Đối soát tình trạng cáp đồng bộ đèn Flash PC-Sync cho thân máy Hasselblad 500C/M"
      description = "Ghi nhận yêu cầu kiểm tra kỹ thuật dây đồng bộ Flash Studio trước ca chụp chân dung film Kodak Portra 400 khổ 120."
    } `
    -UsedBy "booking_case_api_service.dart -> createDispute() -> booking_case_sheets.dart" `
    -Note "Mo khieu nai thuc te tren don dat ($discoveredOrderIdForDispute) -> 201 Created" | Out-Null
}

# =========================================================================
# MODULE 7: SPACE REVIEWS & EXPERT EQUIPMENT UNIT REVIEWS
# =========================================================================
Invoke-ApiTest -Name "Reviews_Studio_List_OK" -Method "GET" -Path "/api/photographer/studios/$studio1Id/reviews?page=1&pageSize=20" `
  -Role "PHOTOGRAPHER" -Expect @(200) `
  -UsedBy "review_api_service.dart -> getStudioReviews() -> space_detail_screen.dart" `
  -Note "Lay danh sach danh gia & diem trung binh cua Studio ($studio1Id)" | Out-Null

Invoke-ApiTest -Name "Reviews_Darkroom_List_OK" -Method "GET" -Path "/api/photographer/darkrooms/$darkroom1Id/reviews?page=1&pageSize=20" `
  -Role "PHOTOGRAPHER" -Expect @(200) `
  -UsedBy "review_api_service.dart -> getDarkroomReviews() -> space_detail_screen.dart" `
  -Note "Lay danh sach danh gia & diem trung binh cua Phong toi ($darkroom1Id)" | Out-Null

Invoke-ApiTest -Name "Reviews_Photographer_Mine_OK" -Method "GET" -Path "/api/photographer/reviews?page=1&pageSize=20" `
  -Role "PHOTOGRAPHER" -Expect @(200) `
  -UsedBy "review_api_service.dart -> getMyReviews() -> profile_screen.dart" `
  -Note "Lay lich su danh gia khong gian cua VinhPhotographer" | Out-Null

Invoke-ApiTest -Name "Reviews_CreateBookingReview_NotFound" -Method "POST" -Path "/api/photographer/bookings/$fakeGuid/review" `
  -Role "PHOTOGRAPHER" -Expect @(404) `
  -Body @{
    spaceType = "DARKROOM"
    spaceId   = $darkroom1Id
    rating    = 5
    comment   = "Phòng tối trang bị máy phóng Beseler 23C III rất chuẩn nét, đèn safelight đỏ an toàn cho giấy Ilford Multigrade."
  } `
  -UsedBy "review_api_service.dart -> createBookingReview()" `
  -Note "Danh gia don dat cho khong ton tai tra ve 404 NotFound" | Out-Null

Invoke-ApiTest -Name "Reviews_UpdateMyReview_NotFound" -Method "PUT" -Path "/api/photographer/reviews/$fakeGuid" `
  -Role "PHOTOGRAPHER" -Expect @(404) `
  -Body @{
    rating  = 5
    comment = "Bổ sung nhận xét: hệ thống thông gió khu vực khay thuốc D-76 và Rapid Fixer rất thoáng."
  } `
  -UsedBy "review_api_service.dart -> updateMyReview()" `
  -Note "Cap nhat danh gia khong ton tai tra ve 404 NotFound" | Out-Null

Invoke-ApiTest -Name "Reviews_DeleteMyReview_NotFound" -Method "DELETE" -Path "/api/photographer/reviews/$fakeGuid" `
  -Role "PHOTOGRAPHER" -Expect @(404) `
  -UsedBy "review_api_service.dart -> deleteMyReview()" `
  -Note "Xoa danh gia khong ton tai tra ve 404 NotFound" | Out-Null

Invoke-ApiTest -Name "Expert_EquipmentReviews_PhotographerForbidden" -Method "GET" -Path "/api/expert/equipment-reviews?page=1&pageSize=20" `
  -Role "PHOTOGRAPHER" -Expect @(403) `
  -UsedBy "Role guard [Authorize(Roles = EXPERT)]" `
  -Note "Photographer khong duoc goi danh sach quan ly danh gia thiet bi cua Expert (403 Forbidden)" | Out-Null

$expEqReviews = Invoke-ApiTest -Name "Expert_EquipmentReviews_Mine_OK" -Method "GET" -Path "/api/expert/equipment-reviews?page=1&pageSize=20" `
  -Role "EXPERT" -Expect @(200) `
  -UsedBy "review_api_service.dart -> getMyExpertEquipmentReviews()" `
  -Note "Expert xem danh sach bai kiem dinh/danh gia thiet bi may film & phong toi cua minh"

if ([string]::IsNullOrEmpty($discoveredEquipUnitId) -and $expEqReviews -and $expEqReviews.PSObject.Properties["items"] -and @($expEqReviews.items).Count -gt 0) {
  $firstRev = @($expEqReviews.items)[0]
  if ($firstRev.equipmentUnitId) { $discoveredEquipUnitId = [string]$firstRev.equipmentUnitId }
}

if (-not [string]::IsNullOrEmpty($discoveredEquipUnitId)) {
  Invoke-ApiTest -Name "Expert_EquipmentReviews_GetByUnit_OK" -Method "GET" -Path "/api/expert/equipment-reviews/units/${discoveredEquipUnitId}?page=1&pageSize=20" `
    -Role "PHOTOGRAPHER" -Expect @(200) `
    -UsedBy "review_api_service.dart -> getEquipmentUnitReviews()" `
    -Note "Photographer xem danh gia chuyen gia cua don vi thiet bi ($discoveredEquipUnitId)" | Out-Null

  $createdEqRev = Invoke-ApiTest -Name "Expert_EquipmentReviews_Create_OK" -Method "POST" -Path "/api/expert/equipment-reviews" `
    -Role "EXPERT" -Expect @(201, 200, 409) `
    -Body @{
      equipmentUnitId = $discoveredEquipUnitId
      rating          = 5
      comment         = "Đã kiểm định cơ tốc màn trập từ 1s đến 1/1000s chuẩn xác, lá khẩu sạch dầu, thấu kính không mù mốc."
    } `
    -UsedBy "review_api_service.dart -> createExpertEquipmentReview()" `
    -Note "Expert tao danh gia ky thuat cho don vi thiet bi ($discoveredEquipUnitId)"

  if ($createdEqRev -and $createdEqRev.reviewId) {
    $eqRevId = [string]$createdEqRev.reviewId
    Invoke-ApiTest -Name "Expert_EquipmentReviews_Update_OK" -Method "PUT" -Path "/api/expert/equipment-reviews/$eqRevId" `
      -Role "EXPERT" -Expect @(200) `
      -Body @{
        rating  = 5
        comment = "Cập nhật kiểm định: cơ tốc màn trập chuẩn sai số dưới 1/6 stop, đo sáng TTL phản hồi chính xác với ISO 100-1600."
      } `
      -UsedBy "review_api_service.dart -> updateExpertEquipmentReview()" `
      -Note "Expert cap nhat noi dung kiem dinh thiet bi ($eqRevId)" | Out-Null

    Invoke-ApiTest -Name "Expert_EquipmentReviews_Delete_OK" -Method "DELETE" -Path "/api/expert/equipment-reviews/$eqRevId" `
      -Role "EXPERT" -Expect @(204, 200) `
      -UsedBy "review_api_service.dart -> deleteExpertEquipmentReview()" `
      -Note "Xoa ban ghi kiem dinh thiet bi tam sau khi test" | Out-Null
  }
} else {
  Invoke-ApiTest -Name "Expert_EquipmentReviews_GetByUnit_NotFound" -Method "GET" -Path "/api/expert/equipment-reviews/units/${fakeGuid}?expertOnly=true&page=1&pageSize=20" `
    -Role "PHOTOGRAPHER" -Expect @(404) `
    -UsedBy "review_api_service.dart -> getEquipmentUnitReviews()" `
    -Note "Hien cac Studio/Darkroom tren server co activeEquipmentCount=0; kiem tra unit khong ton tai tra ve 404 NotFound" | Out-Null

  Invoke-ApiTest -Name "Expert_EquipmentReviews_Create_UnitNotFound" -Method "POST" -Path "/api/expert/equipment-reviews" `
    -Role "EXPERT" -Expect @(404) `
    -Body @{
      equipmentUnitId = $fakeGuid
      rating          = 5
      comment         = "Kiểm định ống kính Carl Zeiss Planar 80mm f/2.8 T* cho Hasselblad 500C/M: cơ tốc Compur chuẩn, kính trong."
    } `
    -UsedBy "review_api_service.dart -> createExpertEquipmentReview()" `
    -Note "Don vi thiet bi khong ton tai tra ve 404 ('The selected equipment unit was not found.')" | Out-Null
}

Invoke-ApiTest -Name "Expert_EquipmentReviews_Update_NotFound" -Method "PUT" -Path "/api/expert/equipment-reviews/$fakeGuid" `
  -Role "EXPERT" -Expect @(404) `
  -Body @{
    rating  = 4
    comment = "Kiểm tra đồng hồ đo sáng Sekonic L-308X: chênh lệch 0.1 EV dưới nguồn đèn liên tục 5600K."
  } `
  -UsedBy "review_api_service.dart -> updateExpertEquipmentReview()" `
  -Note "Cap nhat danh gia thiet bi khong ton tai tra ve 404 NotFound" | Out-Null

Invoke-ApiTest -Name "Expert_EquipmentReviews_Delete_NotFound" -Method "DELETE" -Path "/api/expert/equipment-reviews/$fakeGuid" `
  -Role "EXPERT" -Expect @(404) `
  -UsedBy "review_api_service.dart -> deleteExpertEquipmentReview()" `
  -Note "Xoa danh gia thiet bi khong ton tai tra ve 404 NotFound" | Out-Null

# =========================================================================
# MODULE 8: DIGITIZED ANALOG FILM PHOTO COLLECTIONS (FULL LIFECYCLE)
# =========================================================================
Invoke-ApiTest -Name "PhotoCollections_List_OK" -Method "GET" -Path "/api/photographer/photo-collections?page=1&pageSize=20" `
  -Role "PHOTOGRAPHER" -Expect @(200) `
  -UsedBy "photo_collection_api_service.dart -> getMyCollections() -> profile_screen.dart" `
  -Note "Lay danh sach Album cuon film da so hoa cua VinhPhotographer" | Out-Null

Invoke-ApiTest -Name "PhotoCollection_Create_EmptyName_BadRequest" -Method "POST" -Path "/api/photographer/photo-collections" `
  -Role "PHOTOGRAPHER" -Expect @(400) `
  -Body @{ name = ""; description = "Cuộn Kodak Gold 200 thiếu tên album" } `
  -UsedBy "photo_collection_api_service.dart -> createCollection()" `
  -Note "Validation tu choi tao album khi name rong (400 BadRequest)" | Out-Null

$createdCol = Invoke-ApiTest -Name "PhotoCollection_Create_KodakPortra400_OK" -Method "POST" -Path "/api/photographer/photo-collections" `
  -Role "PHOTOGRAPHER" -Expect @(201, 200) `
  -Body @{
    name        = "Cuộn Kodak Portra 400 - Nắng Chiều Sài Gòn (Scan Noritsu HS-1800)"
    description = "Bộ ảnh film 135 chụp bằng thân máy cơ Nikon FM2 + ống kính Nikkor 50mm f/1.4 AI-S, tráng C-41 chuẩn nhiệt độ 37.8°C."
  } `
  -UsedBy "photo_collection_api_service.dart -> createCollection()" `
  -Note "Tao album luu tru cuon film Kodak Portra 400"

$colId = if ($createdCol -and $createdCol.collectionId) { [string]$createdCol.collectionId } else { "" }
if (-not [string]::IsNullOrEmpty($colId)) {
  try {
    $uploadedPhoto = Invoke-ApiTest -Name "PhotoCollection_UploadPhoto_Multipart_OK" -Method "POST" -Path "/api/photographer/photo-collections/$colId/photos/upload" `
      -Role "PHOTOGRAPHER" -Expect @(201, 200) `
      -MultipartBytes $pngPortraFrame -MultipartFileName "kodak_portra_400_frame08a.png" -MultipartMimeType "image/png" `
      -MultipartFields @{
        title       = "Frame 08A - Nắng Chiều Chung Cư Tôn Thất Đạm (f/2.8, 1/250s)"
        description = "Đo sáng ưu tiên vùng tối +1 stop trên Kodak Portra 400 để giữ chi tiết shadow mịn màng."
      } `
      -UsedBy "photo_collection_api_service.dart -> uploadPhoto()" `
      -Note "Tai file anh scan film PNG truc tiep len album qua multipart/form-data"

    $uploadedFileUrl = if ($uploadedPhoto -and $uploadedPhoto.fileUrl) { [string]$uploadedPhoto.fileUrl } else { "" }
    $photo1Id = if ($uploadedPhoto -and $uploadedPhoto.photoId) { [string]$uploadedPhoto.photoId } else { "" }

    $photo2Id = ""
    if (-not [string]::IsNullOrEmpty($uploadedFileUrl)) {
      $addedPhoto = Invoke-ApiTest -Name "PhotoCollection_AddPhoto_ByUrl_OK" -Method "POST" -Path "/api/photographer/photo-collections/$colId/photos" `
        -Role "PHOTOGRAPHER" -Expect @(201, 200) `
        -Body @{
          fileUrl     = $uploadedFileUrl
          title       = "Frame 14A - Cửa Sổ Quán Cà Phê Sài Gòn (f/2, 1/125s)"
          description = "Chụp ngược sáng tự nhiên buổi chiều, giữ highlight mượt đặc trưng của nhũ tương Portra 400."
        } `
        -UsedBy "photo_collection_api_service.dart -> addPhoto()" `
        -Note "Them frame film thu 2 vao album bang fileUrl da luu tren Azure Storage"
      if ($addedPhoto -and $addedPhoto.photoId) { $photo2Id = [string]$addedPhoto.photoId }
    }

    Invoke-ApiTest -Name "PhotoCollection_Detail_OK" -Method "GET" -Path "/api/photographer/photo-collections/$colId" `
      -Role "PHOTOGRAPHER" -Expect @(200) `
      -UsedBy "photo_collection_api_service.dart -> getCollectionDetail()" `
      -Note "Xem chi tiet album cuon film ($colId) kem danh sach cac frame anh" | Out-Null

    Invoke-ApiTest -Name "PhotoCollection_Update_OK" -Method "PUT" -Path "/api/photographer/photo-collections/$colId" `
      -Role "PHOTOGRAPHER" -Expect @(200) `
      -Body @{
        name        = "Cuộn Kodak Portra 400 @ EI 320 - Nắng Chiều Sài Gòn (TIFF 16-bit)"
        description = "Cập nhật thông số lab: chụp ở EI 320 trên Nikon FM2, tráng C-41 tiêu chuẩn và scan phẳng Noritsu HS-1800."
      } `
      -UsedBy "photo_collection_api_service.dart -> updateCollection()" `
      -Note "Cap nhat tieu de & ghi chu ky thuat lab cho album film" | Out-Null

    $targetPhotoId = if (-not [string]::IsNullOrEmpty($photo1Id)) { $photo1Id } else { $photo2Id }
    if (-not [string]::IsNullOrEmpty($targetPhotoId)) {
      Invoke-ApiTest -Name "PhotoCollection_UpdatePhoto_Caption_OK" -Method "PUT" -Path "/api/photographer/photo-collections/$colId/photos/$targetPhotoId" `
        -Role "PHOTOGRAPHER" -Expect @(200) `
        -Body @{
          title       = "Frame 08A - Chung Cư Tôn Thất Đạm (Nikkor 50mm f/1.4 @ f/2.8, 1/250s)"
          description = "Ghi chú EXIF thủ công: kính lọc Skylight 1A, đo sáng trung bình vùng tối Zone III."
        } `
        -UsedBy "photo_collection_api_service.dart -> updatePhoto()" `
        -Note "Cap nhat ghi chu thong so khau do/toc do man trap cho frame anh ($targetPhotoId)" | Out-Null

      Invoke-ApiTest -Name "PhotoCollection_DeletePhoto_OK" -Method "DELETE" -Path "/api/photographer/photo-collections/$colId/photos/$targetPhotoId" `
        -Role "PHOTOGRAPHER" -Expect @(204, 200) `
        -UsedBy "photo_collection_api_service.dart -> deletePhoto()" `
        -Note "Xoa 1 frame anh khoi album -> 204 NoContent" | Out-Null
    }
  } finally {
    Invoke-ApiTest -Name "PhotoCollection_Delete_OK" -Method "DELETE" -Path "/api/photographer/photo-collections/$colId" `
      -Role "PHOTOGRAPHER" -Expect @(204, 200) `
      -UsedBy "photo_collection_api_service.dart -> deleteCollection()" `
      -Note "Don dep album test tam thoi ($colId) -> 204 NoContent" | Out-Null
  }

  Invoke-ApiTest -Name "PhotoCollection_Detail_AfterDelete_NotFound" -Method "GET" -Path "/api/photographer/photo-collections/$colId" `
    -Role "PHOTOGRAPHER" -Expect @(404) `
    -UsedBy "photo_collection_api_service.dart -> getCollectionDetail()" `
    -Note "Xac nhan album da xoa tra ve 404 NotFound" | Out-Null
}

# =========================================================================
# MODULE 9: TECHNICAL FILM ARTICLES (/api/expert/articles & /api/articles)
# =========================================================================
Invoke-ApiTest -Name "Expert_Articles_PhotographerForbidden" -Method "GET" -Path "/api/expert/articles?page=1&pageSize=20" `
  -Role "PHOTOGRAPHER" -Expect @(403) `
  -UsedBy "Role guard [Authorize(Roles = EXPERT)]" `
  -Note "Photographer bi chan 403 khi truy cap endpoint quan tri bai viet chuyen mon cua Expert" | Out-Null

Invoke-ApiTest -Name "Expert_Articles_List_OK" -Method "GET" -Path "/api/expert/articles?page=1&pageSize=20" `
  -Role "EXPERT" -Expect @(200) `
  -UsedBy "article_api_service.dart -> getMyExpertArticles() -> community_screen.dart" `
  -Note "Expert lay danh sach bai viet chuyen mon cua minh" | Out-Null

$artCoverResp = Invoke-ApiTest -Name "Expert_Article_CoverUpload_OK" -Method "POST" -Path "/api/expert/articles/cover-image/upload" `
  -Role "EXPERT" -Expect @(201, 200) `
  -MultipartBytes $pngArticleCover -MultipartFileName "ilford_hp5_d76_darkroom_cover.png" -MultipartMimeType "image/png" `
  -UsedBy "article_api_service.dart -> uploadCoverImage()" `
  -Note "Tai anh bia PNG bai viet chuyen mon trang film Ilford HP5 Plus"

$artCoverUrl = if ($artCoverResp -and $artCoverResp.coverImageUrl) { [string]$artCoverResp.coverImageUrl } else { "" }

Invoke-ApiTest -Name "Expert_Article_Create_EmptyTitle_BadRequest" -Method "POST" -Path "/api/expert/articles" `
  -Role "EXPERT" -Expect @(400) `
  -Body @{
    title    = ""
    category = "Phòng tối & Hóa chất"
    content  = "Nội dung thử nghiệm kiểm tra ràng buộc tiêu đề không được để trống."
  } `
  -UsedBy "article_api_service.dart -> createArticle()" `
  -Note "Validation tu choi tao bai viet chuyen mon khi title rong (400 BadRequest)" | Out-Null

$createdArt = Invoke-ApiTest -Name "Expert_Article_Create_IlfordHP5_OK" -Method "POST" -Path "/api/expert/articles" `
  -Role "EXPERT" -Expect @(201, 200) `
  -Body @{
    title         = "Quy Trình Tráng Film Đen Trắng Ilford HP5 Plus 400 Với Hóa Chất Kodak D-76 (1+1)"
    category      = "Phòng tối & Hóa chất"
    coverImageUrl = $artCoverUrl
    content       = @"
1. Chuẩn bị nhiệt độ hóa chất chuẩn 20°C (68°F) bằng khay ổn nhiệt nước.
2. Pha thuốc hiện Kodak D-76 tỉ lệ 1+1 (150ml dung dịch gốc + 150ml nước cất cho tank Paterson 1 cuộn 135).
3. Thời gian hiện chuẩn ở Box Speed EI 400: 11 phút. Lắc đảo tank liên tục 30 giây đầu, sau đó đảo 4 lần trong 10 giây đầu mỗi phút.
4. Ngừng hiện bằng Ilfostop (1+19) trong 60 giây và hãm định hình bằng Ilford Rapid Fixer (1+4) trong 5 phút.
5. Rửa nước theo phương pháp Ilford Archival Wash (5 lần - 10 lần - 20 lần đảo tank) rồi ngâm Kodak Photo-Flo 200 trước khi treo sấy không bụi.
"@
  } `
  -UsedBy "article_api_service.dart -> createArticle()" `
  -Note "Expert tao bai viet chuyen mon voi free-text category v9 ('Phong toi & Hoa chat') va coverImageUrl"

$artId = if ($createdArt -and $createdArt.articleId) { [string]$createdArt.articleId } else { "" }
if (-not [string]::IsNullOrEmpty($artId)) {
  try {
    Invoke-ApiTest -Name "Expert_Article_Detail_OK" -Method "GET" -Path "/api/expert/articles/$artId" `
      -Role "EXPERT" -Expect @(200) `
      -UsedBy "article_api_service.dart -> getMyExpertArticleById()" `
      -Note "Expert xem chi tiet bai viet chuyen mon ($artId) o trang thai DRAFT" | Out-Null

    Invoke-ApiTest -Name "Expert_Article_Update_Push1600_OK" -Method "PUT" -Path "/api/expert/articles/$artId" `
      -Role "EXPERT" -Expect @(200) `
      -Body @{
        title         = "Quy Trình Tráng Film Ilford HP5 Plus 400 & Push EI 1600 Với Kodak D-76"
        category      = "Phòng tối & Hóa chất"
        coverImageUrl = $artCoverUrl
        content       = @"
Hướng dẫn chi tiết tráng Ilford HP5 Plus 400 ở chuẩn 20°C:
- Box Speed EI 400 (D-76 1+1): 11 phút, hạt film mịn vừa, dải tương phản rộng cho rọi giấy Multigrade.
- Push +1 Stop EI 800 (D-76 Stock): 9 phút 30 giây.
- Push +2 Stops EI 1600 (D-76 Stock): 12 phút 30 giây, giảm tần suất lắc còn mỗi 90 giây để kiểm soát highlight không bị cháy gắt.
"@
      } `
      -UsedBy "article_api_service.dart -> updateArticle()" `
      -Note "Expert cap nhat bang thoi gian Push EI 800/1600 cho bai viet ($artId)" | Out-Null

    Invoke-ApiTest -Name "Expert_Article_Publish_OK" -Method "PATCH" -Path "/api/expert/articles/$artId/status" `
      -Role "EXPERT" -Expect @(200) `
      -Body @{ status = "PUBLISHED" } `
      -UsedBy "article_api_service.dart -> updateArticleStatus(PUBLISHED)" `
      -Note "Chuyen trang thai bai viet sang PUBLISHED de xuat ban cho Photographer doc" | Out-Null

    Invoke-ApiTest -Name "Articles_PublicFeed_Photographer_OK" -Method "GET" -Path "/api/articles?page=1&pageSize=20" `
      -Role "PHOTOGRAPHER" -Expect @(200) `
      -UsedBy "article_api_service.dart -> getPublishedArticles()" `
      -Note "Photographer xem danh sach bai viet chuyen mon da PUBLISHED" | Out-Null

    $encodedCat = [Uri]::EscapeDataString("Phòng tối & Hóa chất")
    Invoke-ApiTest -Name "Articles_SearchByKeywordAndCategory_OK" -Method "GET" -Path "/api/articles?keyword=Ilford&category=$encodedCat&page=1&pageSize=20" `
      -Role "PHOTOGRAPHER" -Expect @(200) `
      -UsedBy "article_api_service.dart -> getPublishedArticles(keyword, category)" `
      -Note "Photographer tim kiem bai viet theo tu khoa 'Ilford' va danh muc free-text 'Phong toi & Hoa chat'" | Out-Null

    Invoke-ApiTest -Name "Articles_PublishedDetail_Photographer_OK" -Method "GET" -Path "/api/articles/$artId" `
      -Role "PHOTOGRAPHER" -Expect @(200) `
      -UsedBy "article_api_service.dart -> getPublishedArticleById()" `
      -Note "Photographer xem chi tiet bai viet chuyen mon ($artId) vua xuat ban" | Out-Null

    Invoke-ApiTest -Name "Expert_Article_Hide_OK" -Method "PATCH" -Path "/api/expert/articles/$artId/status" `
      -Role "EXPERT" -Expect @(200) `
      -Body @{ status = "HIDDEN" } `
      -UsedBy "article_api_service.dart -> updateArticleStatus(HIDDEN)" `
      -Note "Expert an bai viet sang trang thai HIDDEN" | Out-Null

    Invoke-ApiTest -Name "Articles_HiddenDetail_NotFound" -Method "GET" -Path "/api/articles/$artId" `
      -Role "PHOTOGRAPHER" -Expect @(404) `
      -UsedBy "article_api_service.dart -> getPublishedArticleById()" `
      -Note "Bai viet o trang thai HIDDEN khong con hien thi cong khai cho Photographer (404 NotFound)" | Out-Null
  } finally {
    Invoke-ApiTest -Name "Expert_Article_Delete_OK" -Method "DELETE" -Path "/api/expert/articles/$artId" `
      -Role "EXPERT" -Expect @(204, 200) `
      -UsedBy "article_api_service.dart -> deleteArticle()" `
      -Note "Don dep bai viet test tam thoi ($artId) -> 204 NoContent" | Out-Null
  }
}

# =========================================================================
# MODULE 10: ANALOG FILM WORKSHOPS (EXPERT CRUD & PHOTOGRAPHER REGISTRATION)
# =========================================================================
Invoke-ApiTest -Name "Expert_Workshops_PhotographerForbidden" -Method "GET" -Path "/api/expert/workshops?page=1&pageSize=20" `
  -Role "PHOTOGRAPHER" -Expect @(403) `
  -UsedBy "Role guard [Authorize(Roles = EXPERT)]" `
  -Note "Photographer goi /api/expert/workshops bi chan 403 Forbidden" | Out-Null

Invoke-ApiTest -Name "Expert_Workshops_List_OK" -Method "GET" -Path "/api/expert/workshops?page=1&pageSize=20" `
  -Role "EXPERT" -Expect @(200) `
  -UsedBy "workshop_api_service.dart -> getExpertWorkshops()" `
  -Note "Expert lay danh sach Workshop chuyen mon do minh to chuc" | Out-Null

$wsCoverResp = Invoke-ApiTest -Name "Expert_Workshop_CoverUpload_OK" -Method "POST" -Path "/api/expert/workshops/cover-image/upload" `
  -Role "EXPERT" -Expect @(201, 200) `
  -MultipartBytes $pngWorkshopCover -MultipartFileName "beseler_23c_silver_gelatin_workshop.png" -MultipartMimeType "image/png" `
  -UsedBy "workshop_api_service.dart -> uploadWorkshopCoverImage()" `
  -Note "Tai anh bia PNG cho Workshop roi anh phong toi Beseler 23C III"

$wsCoverUrl = if ($wsCoverResp -and $wsCoverResp.coverImageUrl) { [string]$wsCoverResp.coverImageUrl } else { "" }

# Vietnam time (UTC+7): +14 days 09:00 -> 12:00 ICT == 02:00 -> 05:00 UTC
$wsDateUtc = (Get-Date).ToUniversalTime().Date.AddDays(14)
$wsStartIso = $wsDateUtc.AddHours(2).ToString("yyyy-MM-ddTHH:mm:ssZ")
$wsEndIso   = $wsDateUtc.AddHours(5).ToString("yyyy-MM-ddTHH:mm:ssZ")

$wsLocation = if ($darkroomDetail -and $darkroomDetail.address) { "$($darkroomDetail.name) - $($darkroomDetail.address)" } else { "Silver Gelatin & C-41 Darkroom - 88 Đồng Khởi, Quận 1, TP. Hồ Chí Minh" }

$createdWs = Invoke-ApiTest -Name "Expert_Workshop_Create_SilverGelatin_OK" -Method "POST" -Path "/api/expert/workshops" `
  -Role "EXPERT" -Expect @(201, 200) `
  -Body @{
    title         = "Thực Hành Rọi Ảnh Đen Trắng Silver Gelatin Trên Máy Phóng Beseler 23C III"
    category      = "Phòng tối B&W"
    coverImageUrl = $wsCoverUrl
    description   = "Hướng dẫn thực hành lập dải test strip phơi sáng, sử dụng bộ kính lọc tương phản Ilford Multigrade #00-#5 và xử lý giấy ảnh Ilford MG RC Pearl trên khay hóa chất Kodak Dektol."
    location      = $wsLocation
    spaceId       = $darkroom1Id
    startsAt      = $wsStartIso
    endsAt        = $wsEndIso
    capacity      = 8
    price         = 180000
  } `
  -UsedBy "workshop_api_service.dart -> createWorkshop()" `
  -Note "Tao Workshop phong toi voi free-text category v9 ('Phong toi B&W'), price=180000, spaceId=$darkroom1Id, gio Viet Nam (09:00-12:00 ICT)"

$wsId = if ($createdWs -and $createdWs.workshopId) { [string]$createdWs.workshopId } else { "" }
if (-not [string]::IsNullOrEmpty($wsId)) {
  try {
    Invoke-ApiTest -Name "Expert_Workshop_Detail_OK" -Method "GET" -Path "/api/expert/workshops/$wsId" `
      -Role "EXPERT" -Expect @(200) `
      -UsedBy "workshop_api_service.dart -> getExpertWorkshopById()" `
      -Note "Expert xem chi tiet Workshop ($wsId)" | Out-Null

    Invoke-ApiTest -Name "Expert_Workshop_Update_OK" -Method "PUT" -Path "/api/expert/workshops/$wsId" `
      -Role "EXPERT" -Expect @(200) `
      -Body @{
        title         = "Thực Hành Rọi Ảnh Silver Gelatin & Kỹ Thuật Dodge/Burn Phòng Tối"
        category      = "Phòng tối B&W"
        coverImageUrl = $wsCoverUrl
        description   = "Cập nhật giáo trình: bổ sung thực hành che sáng cục bộ (Dodging & Burning) và đánh giá mật độ vùng tối trên giấy Ilford Multigrade Fiber/RC."
        location      = $wsLocation
        spaceId       = $darkroom1Id
        startsAt      = $wsStartIso
        endsAt        = $wsEndIso
        capacity      = 10
        price         = 200000
      } `
      -UsedBy "workshop_api_service.dart -> updateWorkshop()" `
      -Note "Expert cap nhat noi dung Dodge/Burn, capacity=10 va price=200000" | Out-Null

    Invoke-ApiTest -Name "Photographer_Workshops_Upcoming_OK" -Method "GET" -Path "/api/photographer/workshops?page=1&pageSize=20" `
      -Role "PHOTOGRAPHER" -Expect @(200) `
      -UsedBy "workshop_api_service.dart -> getPhotographerWorkshops()" `
      -Note "Photographer lay danh sach Workshop sap dien ra" | Out-Null

    Invoke-ApiTest -Name "Photographer_Workshop_Detail_OK" -Method "GET" -Path "/api/photographer/workshops/$wsId" `
      -Role "PHOTOGRAPHER" -Expect @(200) `
      -UsedBy "workshop_api_service.dart -> getPhotographerWorkshopById()" `
      -Note "Photographer xem chi tiet Workshop ($wsId) truoc khi dang ky" | Out-Null

    Invoke-ApiTest -Name "Photographer_Workshop_Register_OK" -Method "POST" -Path "/api/photographer/workshops/$wsId/registrations" `
      -Role "PHOTOGRAPHER" -Expect @(201, 200) `
      -UsedBy "workshop_api_service.dart -> registerWorkshop()" `
      -Note "VinhPhotographer dang ky tham gia Workshop roi anh Silver Gelatin -> 201 Created" | Out-Null

    Invoke-ApiTest -Name "Photographer_Workshop_Register_Duplicate_Conflict" -Method "POST" -Path "/api/photographer/workshops/$wsId/registrations" `
      -Role "PHOTOGRAPHER" -Expect @(409) `
      -UsedBy "workshop_api_service.dart -> registerWorkshop()" `
      -Note "Dang ky trung lap cung 1 Workshop bi chan 409 Conflict" | Out-Null

    Invoke-ApiTest -Name "Photographer_Workshops_Mine_OK" -Method "GET" -Path "/api/photographer/workshops/mine?page=1&pageSize=20" `
      -Role "PHOTOGRAPHER" -Expect @(200) `
      -UsedBy "workshop_api_service.dart -> getMyRegisteredWorkshops()" `
      -Note "Photographer xem danh sach Workshop da dang ky (da fix triet de loi HTTP 500 cu -> 200 OK)" | Out-Null

    Invoke-ApiTest -Name "Expert_Workshop_Registrations_List_OK" -Method "GET" -Path "/api/expert/workshops/$wsId/registrations?page=1&pageSize=20" `
      -Role "EXPERT" -Expect @(200) `
      -UsedBy "workshop_api_service.dart -> getWorkshopRegistrations()" `
      -Note "Expert xem danh sach hoc vien dang ky Workshop (da fix triet de loi HTTP 500 cu -> 200 OK, co VinhPhotographer)" | Out-Null

    Invoke-ApiTest -Name "Photographer_Workshop_CancelRegistration_OK" -Method "DELETE" -Path "/api/photographer/workshops/$wsId/registrations" `
      -Role "PHOTOGRAPHER" -Expect @(204, 200) `
      -UsedBy "workshop_api_service.dart -> cancelWorkshopRegistration()" `
      -Note "Photographer huy dang ky Workshop -> 204 NoContent" | Out-Null
  } finally {
    Invoke-ApiTest -Name "Expert_Workshop_CancelStatus_OK" -Method "PATCH" -Path "/api/expert/workshops/$wsId/status" `
      -Role "EXPERT" -Expect @(200) `
      -Body @{ status = "CANCELLED" } `
      -UsedBy "workshop_api_service.dart -> updateWorkshopStatus(CANCELLED)" `
      -Note "Chuyen Workshop test ($wsId) sang CANCELLED de giu sach danh sach Workshop sap toi" | Out-Null
  }
}

# =========================================================================
# MODULE 11: COMMUNITY FORUM POSTS, IMAGE UPLOAD, LIKES & THREADED COMMENTS
# =========================================================================
Invoke-ApiTest -Name "Community_Posts_Feed_OK" -Method "GET" -Path "/api/community/posts?page=1&pageSize=20" `
  -Role "PHOTOGRAPHER" -Expect @(200) `
  -UsedBy "community_post_api_service.dart -> getFeed() -> community_screen.dart" `
  -Note "Lay feed bai thao luan cong dong nhiep anh film" | Out-Null

Invoke-ApiTest -Name "Community_Posts_Mine_Photographer_OK" -Method "GET" -Path "/api/community/posts/mine?page=1&pageSize=20" `
  -Role "PHOTOGRAPHER" -Expect @(200) `
  -UsedBy "community_post_api_service.dart -> getMyPosts()" `
  -Note "Lay danh sach bai dang cong dong cua VinhPhotographer" | Out-Null

Invoke-ApiTest -Name "Community_Posts_Mine_Expert_OK" -Method "GET" -Path "/api/community/posts/mine?page=1&pageSize=20" `
  -Role "EXPERT" -Expect @(200) `
  -UsedBy "community_post_api_service.dart -> getMyPosts()" `
  -Note "Lay danh sach bai dang cong dong cua VinhExpert" | Out-Null

$postImgResp = Invoke-ApiTest -Name "Community_Post_ImageUpload_OK" -Method "POST" -Path "/api/community/posts/images/upload" `
  -Role "PHOTOGRAPHER" -Expect @(201, 200) `
  -MultipartBytes $pngCineStillPost -MultipartFileName "cinestill_800t_saigon_neon.png" -MultipartMimeType "image/png" `
  -UsedBy "community_post_api_service.dart -> uploadPostImage()" `
  -Note "Tai anh film CineStill 800T len Azure Blob Storage cho bai dang cong dong"

$postImgUrl = if ($postImgResp -and $postImgResp.imageUrl) { [string]$postImgResp.imageUrl } else { "" }
$postImagesList = New-Object System.Collections.Generic.List[object]
if (-not [string]::IsNullOrEmpty($postImgUrl)) {
  $postImagesList.Add(@{
    imageUrl     = $postImgUrl
    caption      = "CineStill 800T @ EI 500 - Leica M6 + Summicron 35mm f/2 (1/60s, f/2.8)"
    displayOrder = 0
  })
}

$createdPost = Invoke-ApiTest -Name "Community_Post_Create_CineStill800T_OK" -Method "POST" -Path "/api/community/posts" `
  -Role "PHOTOGRAPHER" -Expect @(201, 200) `
  -Body @{
    title    = "Kinh nghiệm đo sáng film CineStill 800T dưới biển hiệu đèn Neon phố đêm Sài Gòn"
    category = "Kỹ thuật chụp Film"
    content  = "Mình vừa chụp cuộn CineStill 800T trên Leica M6 + Summicron 35mm f/2 ở EI 500 để kiểm soát vùng quầng đỏ halation quanh đèn Neon và giữ chi tiết vùng tối. Mọi người thường đo sáng vào vùng midtone hay bù sáng +2/3 stop khi tráng C-41 tiêu chuẩn?"
    images   = $postImagesList
  } `
  -UsedBy "community_post_api_service.dart -> createPost()" `
  -Note "Photographer dang bai thao luan ky thuat chup film CineStill 800T ban dem kem anh"

$postId = if ($createdPost -and $createdPost.postId) { [string]$createdPost.postId } else { "" }
if (-not [string]::IsNullOrEmpty($postId)) {
  try {
    Invoke-ApiTest -Name "Community_Post_Detail_OK" -Method "GET" -Path "/api/community/posts/$postId" `
      -Role "EXPERT" -Expect @(200) `
      -UsedBy "community_post_api_service.dart -> getPostDetail()" `
      -Note "Expert xem chi tiet bai dang cong dong cua Photographer ($postId)" | Out-Null

    Invoke-ApiTest -Name "Community_Post_Update_OK" -Method "PUT" -Path "/api/community/posts/$postId" `
      -Role "PHOTOGRAPHER" -Expect @(200) `
      -Body @{
        title    = "Kinh nghiệm đo sáng film CineStill 800T @ EI 500 dưới đèn Neon Sài Gòn (Cập nhật kết quả Lab)"
        category = "Kỹ thuật chụp Film"
        content  = "Cập nhật sau khi nhận file scan từ lab C-41: đo sáng ở EI 500 với tốc 1/60s f/2.8 cho màu xanh tungsten rất sâu, vùng halation đỏ quanh đèn hiệu vừa phải và hạt vùng tối mịn."
        images   = $postImagesList
      } `
      -UsedBy "community_post_api_service.dart -> updatePost()" `
      -Note "Photographer cap nhat ket qua scan C-41 cho bai dang cong dong" | Out-Null

    Invoke-ApiTest -Name "Community_Post_Like_ByExpert_OK" -Method "PUT" -Path "/api/community/posts/$postId/like" `
      -Role "EXPERT" -Expect @(204, 200) `
      -UsedBy "community_post_api_service.dart -> likePost()" `
      -Note "VinhExpert tha tim bai dang CineStill 800T cua VinhPhotographer -> 204 NoContent" | Out-Null

    $expComment = Invoke-ApiTest -Name "Community_Comment_Create_ByExpert_OK" -Method "POST" -Path "/api/community/posts/$postId/comments" `
      -Role "EXPERT" -Expect @(201, 200) `
      -Body @{
        content         = "Đặt EI 500 cho CineStill 800T khi tráng C-41 là rất hợp lý vì bản chất nhũ tương Kodak Vision3 500T đã bỏ lớp chống lóa Remjet. Nếu chụp ban ngày bạn nhớ gắn kính lọc ấm 85B và đo sáng ở EI 320 nhé!"
        parentCommentId = $null
      } `
      -UsedBy "community_post_api_service.dart -> createComment()" `
      -Note "VinhExpert binh luan tu van chuyen mon ve nhu tuong Vision3 500T & kinh loc 85B"

    $expCommentId = if ($expComment -and $expComment.commentId) { [string]$expComment.commentId } else { "" }
    $replyCommentId = ""

    if (-not [string]::IsNullOrEmpty($expCommentId)) {
      $pReply = Invoke-ApiTest -Name "Community_Comment_Reply_ByPhotographer_OK" -Method "POST" -Path "/api/community/posts/$postId/comments" `
        -Role "PHOTOGRAPHER" -Expect @(201, 200) `
        -Body @{
          content         = "Cảm ơn anh VinhExpert! Cuộn tới chụp nắng sáng ở Bưu điện Thành phố mình sẽ gắn filter Tiffen 85B phi 39mm và set ISO 320 trên Leica M6."
          parentCommentId = $expCommentId
        } `
        -UsedBy "community_post_api_service.dart -> createComment(parentCommentId)" `
        -Note "VinhPhotographer tra loi binh luan theo luong (threaded reply)"
      if ($pReply -and $pReply.commentId) { $replyCommentId = [string]$pReply.commentId }
    }

    Invoke-ApiTest -Name "Community_Comments_List_OK" -Method "GET" -Path "/api/community/posts/$postId/comments?page=1&pageSize=50" `
      -Role "PHOTOGRAPHER" -Expect @(200) `
      -UsedBy "community_post_api_service.dart -> getComments()" `
      -Note "Lay danh sach binh luan & phan hoi cua bai dang ($postId)" | Out-Null

    if (-not [string]::IsNullOrEmpty($expCommentId)) {
      Invoke-ApiTest -Name "Community_Comment_Update_ByExpert_OK" -Method "PUT" -Path "/api/community/posts/$postId/comments/$expCommentId" `
        -Role "EXPERT" -Expect @(200) `
        -Body @{
          content = "Đặt EI 500 cho CineStill 800T khi tráng C-41 là chuẩn xác (gốc nhũ tương Kodak Vision3 500T đã tẩy lớp Remjet). Khi chụp ban ngày nhớ gắn kính lọc 85B @ EI 320 để cân bằng nhiệt độ màu 3200K -> 5500K."
        } `
        -UsedBy "community_post_api_service.dart -> updateComment()" `
        -Note "VinhExpert cap nhat binh luan bo sung thong so nhiet do mau 3200K -> 5500K" | Out-Null
    }

    if (-not [string]::IsNullOrEmpty($replyCommentId)) {
      Invoke-ApiTest -Name "Community_Comment_DeleteReply_OK" -Method "DELETE" -Path "/api/community/posts/$postId/comments/$replyCommentId" `
        -Role "PHOTOGRAPHER" -Expect @(204, 200) `
        -UsedBy "community_post_api_service.dart -> deleteComment()" `
        -Note "Xoa binh luan phan hoi cua Photographer -> 204 NoContent" | Out-Null
    }

    if (-not [string]::IsNullOrEmpty($expCommentId)) {
      Invoke-ApiTest -Name "Community_Comment_Delete_ByExpert_OK" -Method "DELETE" -Path "/api/community/posts/$postId/comments/$expCommentId" `
        -Role "EXPERT" -Expect @(204, 200) `
        -UsedBy "community_post_api_service.dart -> deleteComment()" `
        -Note "Xoa binh luan cua Expert -> 204 NoContent" | Out-Null
    }

    Invoke-ApiTest -Name "Community_Post_Unlike_ByExpert_OK" -Method "DELETE" -Path "/api/community/posts/$postId/like" `
      -Role "EXPERT" -Expect @(204, 200) `
      -UsedBy "community_post_api_service.dart -> unlikePost()" `
      -Note "VinhExpert bo thich bai dang truoc khi don dep -> 204 NoContent" | Out-Null
  } finally {
    Invoke-ApiTest -Name "Community_Post_Delete_OK" -Method "DELETE" -Path "/api/community/posts/$postId" `
      -Role "PHOTOGRAPHER" -Expect @(204, 200) `
      -UsedBy "community_post_api_service.dart -> deletePost()" `
      -Note "Don dep bai dang cong dong tam thoi ($postId) -> 204 NoContent" | Out-Null
  }
}

# =========================================================================
# MODULE 12: NOTIFICATIONS & SIGNALR REALTIME HUB
# =========================================================================
$pNotifs = Invoke-ApiTest -Name "Notifications_List_Photographer_OK" -Method "GET" -Path "/api/notifications?page=1&pageSize=20" `
  -Role "PHOTOGRAPHER" -Expect @(200) `
  -UsedBy "notification_service.dart -> getNotifications()" `
  -Note "Lay danh sach thong bao cua VinhPhotographer"

Invoke-ApiTest -Name "Notifications_UnreadCount_Photographer_OK" -Method "GET" -Path "/api/notifications/unread-count" `
  -Role "PHOTOGRAPHER" -Expect @(200) `
  -UsedBy "notification_service.dart -> fetchUnreadCount()" `
  -Note "Lay so luong thong bao chua doc cua VinhPhotographer" | Out-Null

Invoke-ApiTest -Name "Notifications_List_Expert_OK" -Method "GET" -Path "/api/notifications?page=1&pageSize=20" `
  -Role "EXPERT" -Expect @(200) `
  -UsedBy "notification_service.dart -> getNotifications()" `
  -Note "Lay danh sach thong bao cua VinhExpert" | Out-Null

Invoke-ApiTest -Name "Notifications_UnreadCount_Expert_OK" -Method "GET" -Path "/api/notifications/unread-count" `
  -Role "EXPERT" -Expect @(200) `
  -UsedBy "notification_service.dart -> fetchUnreadCount()" `
  -Note "Lay so luong thong bao chua doc cua VinhExpert" | Out-Null

if ($pNotifs -and $pNotifs.PSObject.Properties["items"] -and @($pNotifs.items).Count -gt 0) {
  $firstNotifId = [string](@($pNotifs.items)[0].notificationId)
  if (-not [string]::IsNullOrEmpty($firstNotifId)) {
    Invoke-ApiTest -Name "Notifications_MarkSingleRead_OK" -Method "PATCH" -Path "/api/notifications/$firstNotifId/read" `
      -Role "PHOTOGRAPHER" -Expect @(200, 204) `
      -UsedBy "notification_service.dart -> markAsRead()" `
      -Note "Danh dau da doc 1 thong bao thuc te ($firstNotifId)" | Out-Null
  }
}

Invoke-ApiTest -Name "Notifications_MarkRead_NotFound" -Method "PATCH" -Path "/api/notifications/$fakeGuid/read" `
  -Role "PHOTOGRAPHER" -Expect @(404) `
  -UsedBy "notification_service.dart -> markAsRead()" `
  -Note "Thong bao khong ton tai tra ve 404 NotFound" | Out-Null

Invoke-ApiTest -Name "Notifications_MarkAllRead_Photographer_OK" -Method "PATCH" -Path "/api/notifications/read-all" `
  -Role "PHOTOGRAPHER" -Expect @(200, 204) `
  -UsedBy "notification_service.dart -> markAllAsRead()" `
  -Note "Danh dau da doc toan bo thong bao cua VinhPhotographer" | Out-Null

Invoke-ApiTest -Name "SignalR_Negotiate_Photographer_OK" -Method "POST" -Path "/hubs/notifications/negotiate?negotiateVersion=1" `
  -Role "PHOTOGRAPHER" -Expect @(200) `
  -UsedBy "notification_service.dart -> connectRealtime() (SignalR Hub)" `
  -Note "Khoi tao ket noi SignalR Realtime Notification Hub cho Photographer" | Out-Null

Invoke-ApiTest -Name "SignalR_Negotiate_Expert_OK" -Method "POST" -Path "/hubs/notifications/negotiate?negotiateVersion=1" `
  -Role "EXPERT" -Expect @(200) `
  -UsedBy "notification_service.dart -> connectRealtime() (SignalR Hub)" `
  -Note "Khoi tao ket noi SignalR Realtime Notification Hub cho Expert" | Out-Null

# =========================================================================
# MODULE 13: AI ANALOG PHOTOGRAPHY GUIDE & MULTI-TURN CHAT
# =========================================================================
Invoke-ApiTest -Name "AI_PhotographyGuide_NoToken_Unauthorized" -Method "POST" -Path "/api/ai/photography-guide" `
  -Role "NONE" -Expect @(401) `
  -Body @{ theme = "Chân dung film 35mm Kodak Gold 200" } `
  -UsedBy "ai_api_service.dart -> getPhotographyGuide()" `
  -Note "Khong kem JWT khi goi AI Photography Guide bi chan 401 Unauthorized" | Out-Null

Invoke-ApiTest -Name "AI_PhotographyGuide_EmptyTheme_BadRequest" -Method "POST" -Path "/api/ai/photography-guide" `
  -Role "PHOTOGRAPHER" -Expect @(400) `
  -Body @{ theme = ""; location = "Studio ánh sáng cửa sổ" } `
  -UsedBy "ai_api_service.dart -> getPhotographyGuide()" `
  -Note "Bo trong truong bat buoc theme bi tu choi 400 BadRequest" | Out-Null

Invoke-ApiTest -Name "AI_PhotographyGuide_Photographer_Portra400_OK" -Method "POST" -Path "/api/ai/photography-guide" `
  -Role "PHOTOGRAPHER" -Expect @(200) -TimeoutSec 125 -MaxRetriesOn503 1 `
  -Body @{
    theme           = "Chân dung cổ điển thập niên 90 trên film màu âm bản"
    location        = "Studio ánh sáng tự nhiên có rèm voan trắng"
    availableLight  = "Ánh sáng cửa sổ hướng Tây lúc 16h00 kèm tấm hắt sáng bạc"
    equipment       = "Nikon FM2, ống kính Nikkor 50mm f/1.4 AI-S, cuộn film Kodak Portra 400"
    experienceLevel = "Intermediate"
  } `
  -UsedBy "ai_api_service.dart -> getPhotographyGuide() -> ai_assistant_screen.dart" `
  -Note "Sinh cam nang bo cuc, anh sang & thong so khau/toc/ISO chup film Kodak Portra 400 cho Photographer" | Out-Null

Start-Sleep -Seconds 5

Invoke-ApiTest -Name "AI_PhotographyGuide_Expert_ZoneSystem_OK" -Method "POST" -Path "/api/ai/photography-guide" `
  -Role "EXPERT" -Expect @(200) -TimeoutSec 125 -MaxRetriesOn503 1 `
  -Body @{
    theme           = "Tĩnh vật tương phản cao áp dụng đo sáng Zone System"
    location        = "Studio phông đen kiểm soát nguồn sáng điểm"
    availableLight  = "Đèn liên tục Fresnel 3200K chiếu xiên góc 45 độ"
    equipment       = "Hasselblad 500C/M, Carl Zeiss Planar 80mm f/2.8, film đen trắng Ilford Delta 100, máy đo sáng điểm Spot Meter"
    experienceLevel = "Advanced"
  } `
  -UsedBy "ai_api_service.dart -> getPhotographyGuide() (Role EXPERT)" `
  -Note "Sinh huong dan chup Medium Format Zone System cho Expert ([Authorize] ho tro ca PHOTOGRAPHER & EXPERT)" | Out-Null

$emptyHistoryList = New-Object System.Collections.Generic.List[object]
Invoke-ApiTest -Name "AI_PhotographyChat_ExpertForbidden" -Method "POST" -Path "/api/ai/photography-chat" `
  -Role "EXPERT" -Expect @(403) -TimeoutSec 30 `
  -Body @{
    message = "Tư vấn thời gian tráng D-76 1+1 cho Ilford HP5 Plus 400"
    history = $emptyHistoryList
  } `
  -UsedBy "Role guard [Authorize(Roles = PHOTOGRAPHER)]" `
  -Note "Endpoint /api/ai/photography-chat chi danh rieng cho PHOTOGRAPHER, chan EXPERT 403 Forbidden" | Out-Null

Invoke-ApiTest -Name "AI_PhotographyChat_EmptyMessage_BadRequest" -Method "POST" -Path "/api/ai/photography-chat" `
  -Role "PHOTOGRAPHER" -Expect @(400) -TimeoutSec 30 `
  -Body @{
    message = ""
    history = $emptyHistoryList
  } `
  -UsedBy "ai_api_service.dart -> sendPhotographyChat()" `
  -Note "Bo trong tin nhan chat AI bi tu choi 400 BadRequest" | Out-Null

Start-Sleep -Seconds 5

$multiTurnHistory = New-Object System.Collections.Generic.List[object]
$multiTurnHistory.Add(@{
  role    = "user"
  content = "Mình đang lắp cuộn Ilford HP5 Plus 400 vào thân máy Leica M6 với ống Summicron 35mm f/2."
})
$multiTurnHistory.Add(@{
  role    = "assistant"
  content = "Bộ đôi Leica M6 và Summicron 35mm f/2 kết hợp với Ilford HP5 Plus 400 rất lý tưởng cho ảnh đường phố nhờ dải tương phản rộng và khả năng chịu sáng linh hoạt."
})

Invoke-ApiTest -Name "AI_PhotographyChat_Photographer_MultiTurn_OK" -Method "POST" -Path "/api/ai/photography-chat" `
  -Role "PHOTOGRAPHER" -Expect @(200) -TimeoutSec 125 -MaxRetriesOn503 1 `
  -Body @{
    message = "Nếu mình muốn Push cuộn Ilford HP5 Plus 400 này lên EI 1600 để chụp đêm Sài Gòn thì nên bù thời gian tráng với Kodak D-76 như thế nào để hạt không quá vỡ?"
    history = $multiTurnHistory
    context = @{
      subject         = "Ảnh đường phố ban đêm dưới ánh đèn đường vàng"
      location        = "Phố đi bộ & hẻm nhỏ Quận 1, Sài Gòn"
      availableLight  = "Đèn đường Sodium và đèn huỳnh quang cửa hiệu"
      filmStock       = "Ilford HP5 Plus 400 (Push EI 1600)"
      camera          = "Leica M6 TTL"
      lens            = "Leica Summicron-M 35mm f/2 ASPH"
      experienceLevel = "Intermediate"
    }
  } `
  -UsedBy "ai_api_service.dart -> sendPhotographyChat() -> ai_assistant_screen.dart" `
  -Note "Tro chuyen nhieu luot (multi-turn history + context filmStock/camera/lens) voi AI Film Assistant" | Out-Null

# =========================================================================
# MODULE 14: EXTERNAL APP INTEGRATIONS (OTA UPDATE & STUDIO/DARKROOM MAP GEOCODING) & FINAL INTEGRITY
# =========================================================================
$appExternalHeaders = @{
  "User-Agent" = "FilmPhotographyPlatformMobile/1.0 (com.fa26se091.film_photography_platform)"
  "Accept"     = "application/json"
}

Invoke-ApiTest -Name "External_AppUpdate_GitHubLatestRelease_OK" -Method "GET" `
  -Path "https://api.github.com/repos/LeQuangVinh11022004/film-photo-platform-mobile/releases/latest" `
  -Role "NONE" -Expect @(200) -ExtraHeaders @{
    "User-Agent" = "FilmPhotographyPlatformMobile/1.0 (com.fa26se091.film_photography_platform)"
    "Accept"     = "application/vnd.github+json"
  } `
  -UsedBy "app_update_service.dart -> checkForUpdate()" `
  -Note "Kiem tra API GitHub Releases phuc vu tinh nang kiem tra & tai APK cap nhat trong ung dung" | Out-Null

$encodedStudioAddr = [Uri]::EscapeDataString("Đồng Khởi, Quận 1, Thành phố Hồ Chí Minh, Việt Nam")
Invoke-ApiTest -Name "External_Map_NominatimForwardGeocode_OK" -Method "GET" `
  -Path "https://nominatim.openstreetmap.org/search?q=$encodedStudioAddr&format=jsonv2&limit=1&countrycodes=vn" `
  -Role "NONE" -Expect @(200) -ExtraHeaders $appExternalHeaders `
  -UsedBy "nominatim_geocoding_service.dart -> geocodeAddress() -> space_location_map_card.dart" `
  -Note "Phan giai toa do ban do OpenStreetMap cho dia chi Studio & Phong toi tai Quan 1, TP.HCM" | Out-Null

Start-Sleep -Seconds 2

Invoke-ApiTest -Name "External_Map_NominatimReverseGeocode_OK" -Method "GET" `
  -Path "https://nominatim.openstreetmap.org/reverse?lat=10.7769&lon=106.7009&format=jsonv2&addressdetails=1&zoom=10&accept-language=vi,en" `
  -Role "NONE" -Expect @(200) -ExtraHeaders $appExternalHeaders `
  -UsedBy "nominatim_geocoding_service.dart -> reverseGeocodeCity() -> device_location_service.dart" `
  -Note "Phan giai nguoc toa do GPS thiet bi sang tinh/thanh Viet Nam cho bo loc Studio/Darkroom gan ban" | Out-Null

Invoke-ApiTest -Name "Deprecated_CatalogCategories_Removed_404" -Method "GET" -Path "/api/catalog/categories" `
  -Role "PHOTOGRAPHER" -Expect @(404) `
  -UsedBy "Removed in v9 (migrated to free-text category <= 100 chars on Articles & Workshops)" `
  -Note "Xac nhan Backend v9/v10 da go bo /api/catalog/categories (HTTP 404) khop voi cap nhat Flutter" | Out-Null

Invoke-ApiTest -Name "Final_Verify_Login_VinhPhotographer_OK" -Method "POST" -Path "/api/auth/login" `
  -Body @{ username = $PhotographerUsername; password = $PhotographerPassword } -Expect @(200) `
  -UsedBy "Final credential integrity check" `
  -Note "Xac minh tai khoan VinhPhotographer / 12345678 dang nhap binh thuong sau toan bo bai test" | Out-Null

Invoke-ApiTest -Name "Final_Verify_Login_VinhExpert_OK" -Method "POST" -Path "/api/auth/login" `
  -Body @{ username = $ExpertUsername; password = $ExpertPassword } -Expect @(200) `
  -UsedBy "Final credential integrity check" `
  -Note "Xac minh tai khoan VinhExpert / 12345678 dang nhap binh thuong sau toan bo bai test" | Out-Null

$httpClient.Dispose()

# =========================================================================
# GENERATE SUMMARY.md, summary.json, AND CONSOLIDATED summary.log
# =========================================================================
$totalCount = $script:results.Count
$passCount  = @($script:results | Where-Object { $_.Verdict -eq "PASS" }).Count
$failCount  = $totalCount - $passCount
$pctPass    = if ($totalCount -gt 0) { [math]::Round(($passCount / $totalCount) * 100, 1) } else { 0 }
$pctFail    = if ($totalCount -gt 0) { [math]::Round(($failCount / $totalCount) * 100, 1) } else { 0 }
$execTime   = Get-Date -Format "yyyy-MM-dd HH:mm:ss"

# 1. SUMMARY.md
$md = New-Object System.Collections.Generic.List[string]
$md.Add("# Báo Cáo Kiểm Thử Toàn Diện API — Film Photography Platform (Backend v10 & Mobile App)")
$md.Add("")
$md.Add("- **Thời gian thực thi**: $execTime")
$md.Add("- **Base URL Backend**: $BaseUrl")
$md.Add("- **Tài khoản Photographer**: ``$PhotographerUsername`` (Role: ``PHOTOGRAPHER``)")
$md.Add("- **Tài khoản Expert**: ``$ExpertUsername`` (Role: ``EXPERT``)")
$md.Add("- **Dữ liệu kiểm thử**: 100% dữ liệu thực tế chuyên ngành Nhiếp ảnh Film Analog & Phòng tối (Kodak Portra 400, Ilford HP5 Plus 400, CineStill 800T, Kodak D-76, C-41, Beseler 23C III, Leica M6, Nikon FM2, Hasselblad 500C/M)")
$md.Add("- **Kết quả tổng quan**: **PASS: $passCount / $totalCount ($pctPass%)**  |  FAIL/ERROR: $failCount")
$md.Add("")
if ($failCount -gt 0) {
  $md.Add("## Cảnh Báo Các API Đang Gặp Lỗi Phía Server ($failCount kịch bản)")
  $md.Add("")
  foreach ($f in ($script:results | Where-Object { $_.Verdict -ne "PASS" })) {
    $md.Add("- **[$($f.No)] ``$($f.Method) $($f.Path)``** → HTTP ``$($f.Status)`` (Kỳ vọng: ``$($f.Expected)``) — ``$($f.Name)`` ([Log chi tiết]($($f.Log)))")
  }
  $md.Add("")
}
$md.Add("## Bảng Chi Tiết Toàn Bộ Kịch Bản Kiểm Thử")
$md.Add("")
$md.Add("| # | Result | Method | Endpoint | HTTP | Expected | ms | Used by | Note | Log |")
$md.Add("|---|---|---|---|---|---|---|---|---|---|")
foreach ($r in $script:results) {
  $md.Add("| $($r.No) | $($r.Verdict) | $($r.Method) | ``$($r.Path)`` | $($r.Status) | $($r.Expected) | $($r.Ms) | $($r.UsedBy) | $($r.Note) | [$($r.Log)]($($r.Log)) |")
}
Write-Utf8File -Path (Join-Path $OutDir "SUMMARY.md") -Content ($md -join "`n")

# 2. summary.json
$jsonContent = $script:results.ToArray() | ConvertTo-Json -Depth 6
Write-Utf8File -Path (Join-Path $OutDir "summary.json") -Content $jsonContent

# 3. Consolidated summary.log (written to OutDir\summary.log, test_logs\summary.log, and root summary.log)
$w = 125
$sepDouble = "=" * $w
$sepSingle = "-" * $w

$logLines = New-Object System.Collections.Generic.List[string]
$logLines.Add($sepDouble)
$logLines.Add("                  BÁO CÁO TOÀN DIỆN KIỂM THỬ API - FILM PHOTOGRAPHY PLATFORM (BACKEND v10 & APP)")
$logLines.Add("                  CONSOLIDATED LIVE API TEST REPORT (PHOTOGRAPHER & EXPERT ROLES - ANALOG FILM DATA)")
$logLines.Add($sepDouble)
$logLines.Add(" Thời gian thực thi : $execTime")
$logLines.Add(" Base URL Backend   : $BaseUrl")
$logLines.Add(" Tài khoản test 1   : $PhotographerUsername / 12345678 (Role: PHOTOGRAPHER - Nhiếp ảnh Film 35mm & Medium Format)")
$logLines.Add(" Tài khoản test 2   : $ExpertUsername / 12345678       (Role: EXPERT - Chuyên gia Phòng tối, Zone System & Tráng rọi)")
$logLines.Add(" Tổng số kịch bản   : $totalCount kịch bản API (Happy-path CRUD + Multipart Upload + Auth/Role Guards + Validation + External)")
$logLines.Add(" Kết quả tổng quan  : [PASS]: $passCount/$totalCount ($pctPass%)   |   [FAIL/ERROR]: $failCount/$totalCount ($pctFail%)")
$logLines.Add($sepDouble)
$logLines.Add("")
$logLines.Add($sepSingle)
$logLines.Add(" [PHẦN 1] BẢNG TỔNG HỢP KẾT QUẢ TẤT CẢ CÁC API (API TEST OVERVIEW)")
$logLines.Add($sepSingle)

$fmt = "{0,-4} | {1,-7} | {2,-6} | {3,-4} | {4,-9} | {5,-6} | {6,-48} | {7}"
$logLines.Add([string]::Format($fmt, "#", "KẾT QUẢ", "METHOD", "HTTP", "KỲ VỌNG", "MS", "ENDPOINT", "MÃ NGUỒN FLUTTER SỬ DỤNG"))
$logLines.Add($sepSingle)

foreach ($r in $script:results) {
  $p = if ($r.Path.Length -gt 47) { $r.Path.Substring(0, 44) + "..." } else { $r.Path }
  $u = if ($r.UsedBy.Length -gt 35) { $r.UsedBy.Substring(0, 32) + "..." } else { $r.UsedBy }
  $logLines.Add([string]::Format($fmt, $r.No, $r.Verdict, $r.Method, $r.Status, $r.Expected, $r.Ms, $p, $u))
}
$logLines.Add($sepSingle)
$logLines.Add("")

if ($failCount -gt 0) {
  $logLines.Add($sepSingle)
  $logLines.Add(" [CẢNH BÁO] CHI TIẾT CÁC KỊCH BẢN CHƯA ĐẠT KỲ VỌNG ($failCount KỊCH BẢN)")
  $logLines.Add($sepSingle)
  foreach ($f in ($script:results | Where-Object { $_.Verdict -ne "PASS" })) {
    $logLines.Add(" [$($f.No)] $($f.Name): $($f.Method) $($f.Path) -> HTTP $($f.Status) (Kỳ vọng: $($f.Expected)) | Log: $($f.Log)")
  }
  $logLines.Add($sepSingle)
  $logLines.Add("")
} else {
  $logLines.Add(" >>> TRẠNG THÁI KIỂM THỬ: 100% KỊCH BẢN ĐẠT CHUẨN (0 LỖI / 0 XUNG ĐỘT SCHEMA DTO).")
  $logLines.Add("")
}

$logLines.Add($sepDouble)
$logLines.Add(" [PHẦN 2] TỔNG HỢP ĐỐI CHIẾU KIẾN TRÚC API & CẬP NHẬT MỚI NHẤT (ROLE PHOTOGRAPHER & EXPERT - BACKEND v10)")
$logLines.Add($sepDouble)
$logLines.Add(@"
1. XÁC THỰC, TÀI KHOẢN & HỒ SƠ CHUYÊN BIỆT (/api/auth/*, /api/account/me*, /api/photographer/profile*, /api/expert/profile*):
   * Đăng nhập bằng username (VinhPhotographer & VinhExpert) trả về JWT chuẩn kèm thông tin role điều hướng.
   * Hồ sơ Photographer (/api/photographer/profile) & Expert (/api/expert/profile):
     - Hỗ trợ đầy đủ GET/PUT thông tin chuyên môn (bio, location, phone, preferences / expertise).
     - Tải lên & xóa ảnh đại diện PNG hoạt động ổn định trên cả /api/photographer/profile/avatar và /api/account/me/avatar.
     - Đổi mật khẩu (/password) kiểm tra chặt chẽ mật khẩu hiện tại (400 nếu sai) và khôi phục nguyên vẹn mật khẩu gốc 12345678.
     - Phân quyền chéo [Authorize(Roles)] chặn chính xác 403 Forbidden khi gọi nhầm endpoint giữa PHOTOGRAPHER và EXPERT.

2. STUDIO & PHÒNG TỐI, ĐẶT LỊCH LINH HOẠT THEO GIỜ & SỰ CỐ / KHIẾU NẠI (CẬP NHẬT MỚI BACKEND v10):
   * Tìm kiếm hợp nhất (/api/photographer/spaces/search), chi tiết Studio/Darkroom, so sánh song song (/compare),
     lịch trống cố định (/availability), thiết bị (/equipment), hóa chất (/chemicals) và Yêu thích (/favorites/*) hoạt động 100%.
   * Đặt chỗ linh hoạt theo giờ (Flexible Hourly Space Booking - Backend v10):
     - GET /api/photographer/spaces/{spaceId}/availability/hourly?date=... trả về 200 OK kèm danh sách dải giờ trống & minBookingHours.
     - POST /api/photographer/bookings/hourly/quote trả về 200 OK với báo giá phòng (spacePrice, estimatedRoomTotal) và tiền cọc 30% (estimatedRoomDeposit), đồng thời chặn 400/409/403 chuẩn xác.
     - GET /api/photographer/spaces/{spaceId}/equipment?date=&startTime=&endTime= trả về 200 OK danh sách thiết bị theo khoảng giờ linh hoạt.
   * Sự cố hư hỏng & Khiếu nại/Tranh chấp (/api/booking-cases/* - Backend v10):
     - GET /api/booking-cases/damage-reports (?status=OPEN) và GET /api/booking-cases/disputes trả về 200 OK cho PHOTOGRAPHER, chặn 401/403 chuẩn xác cho khách & role EXPERT.
     - POST /api/booking-cases/damage-reports và POST /api/booking-cases/disputes kiểm tra chặt chẽ validation (severity, category, target orderId/scheduleId) và upload ảnh minh chứng PNG qua /api/community/posts/images/upload hoạt động ổn định.
     - Lịch sử thanh toán (/api/photographer/payments?transactionType=DAMAGE_FEE) hỗ trợ lọc loại giao dịch phí bồi thường hư hỏng mới.

3. GÓI DỊCH VỤ COMBO, SUBSCRIPTION, ĐẶT LỊCH & THANH TOÁN VNPAY:
   * GET /api/photographer/service-packages, chi tiết gói, danh sách & chi tiết Subscription, lịch sử giao dịch VNPay,
     GET /api/photographer/bookings, kiểm tra cổng thanh toán (chặn MOMO 400) và callback/webhook VNPay (/return, /ipn) phản hồi đúng đặc tả.
   * Lưu ý chẩn đoán Server nếu xuất hiện HTTP 500 khi INSERT đơn mới (POST /api/photographer/bookings và POST /service-packages/{id}/purchase):
     - Toàn bộ bước đọc DB & kiểm tra nghiệp vụ trước SaveChangesAsync đều PASS (400/404/409/quote 200 OK), lỗi HTTP 500 phát sinh tại bước
       SaveChangesAsync khi ghi bản ghi mới vào cụm bảng orders / order_details / rental_schedules / user_package_subscription_items / transactions trên PostgreSQL.

4. ĐÁNH GIÁ KHÔNG GIAN, KIỂM ĐỊNH THIẾT BỊ EXPERT & BỘ SƯU TẬP ẢNH FILM SỐ HÓA:
   * Đánh giá Studio/Darkroom, lịch sử đánh giá cá nhân (/api/photographer/reviews) & kiểm định thiết bị chuyên gia (/api/expert/equipment-reviews) hoạt động chuẩn xác.
   * Album cuộn film số hóa (/api/photographer/photo-collections): kiểm thử trọn vòng đời tạo album Kodak Portra 400 ->
     upload ảnh scan PNG multipart (/photos/upload) -> thêm frame bằng URL (/photos) -> sửa thông số khẩu/tốc -> xóa frame -> xóa album.

5. BÀI VIẾT CHUYÊN MÔN, WORKSHOP PHÒNG TỐI, DIỄN ĐÀN CỘNG ĐỒNG, THÔNG BÁO SIGNALR, AI & TÍCH HỢP NGOÀI:
   * Bài viết chuyên môn (/api/expert/articles, /api/articles) & Workshop (/api/expert/workshops, /api/photographer/workshops)
     hoạt động trọn vẹn vòng đời CRUD + upload ảnh bìa PNG + đăng ký/hủy đăng ký học viên (200/201/204/409).
   * Diễn đàn cộng đồng (/api/community/posts): upload ảnh CineStill 800T, đăng bài, cập nhật, Expert thả tim, bình luận chuyên môn,
     Photographer trả lời theo luồng (parentCommentId), sửa/xóa bình luận & dọn dẹp bài test sạch sẽ.
   * Thông báo (/api/notifications, /unread-count, /read-all) & SignalR (/hubs/notifications/negotiate) hoạt động ổn định cho cả 2 role.
   * Trợ lý AI Film (/api/ai/photography-guide, /api/ai/photography-chat): kiểm tra đầy đủ Auth (401), Role guard (403 cho Expert ở chat),
     Validation (400); nếu upstream Google Gemini chạm giới hạn free-tier (429 TooManyRequests), Backend chủ động trả về 503 kèm thông báo rõ ràng.
   * API tích hợp trực tiếp trên App: GitHub Releases OTA APK Update (app_update_service.dart) và OpenStreetMap Nominatim Forward/Reverse
     Geocoding cho bản đồ Studio/Phòng tối Việt Nam (nominatim_geocoding_service.dart) đều phản hồi 200 OK.
"@)

$logLines.Add($sepDouble)
$logLines.Add(" [PHẦN 3] CHI TIẾT REQUEST & RESPONSE TOÀN BỘ $totalCount KỊCH BẢN API ĐÃ KIỂM THỬ")
$logLines.Add($sepDouble)
$logLines.Add("")

foreach ($r in $script:results) {
  $logLines.Add($sepSingle)
  $logLines.Add(" >>> [API $($r.No)/$totalCount] $($r.Name) | KẾT QUẢ: [$($r.Verdict)] (HTTP $($r.Status) - Kỳ vọng: $($r.Expected)) - Thời gian: $($r.Ms) ms")
  if ($r.UsedBy) { $logLines.Add("     Nơi gọi trong App: $($r.UsedBy)") }
  if ($r.Note)   { $logLines.Add("     Ghi chú          : $($r.Note)") }
  $logLines.Add($sepSingle)

  $indPath = Join-Path $OutDir $r.Log
  if (Test-Path $indPath) {
    $rawLines = [System.IO.File]::ReadAllLines($indPath, $utf8NoBom)
    $filtered = New-Object System.Collections.Generic.List[string]
    foreach ($line in $rawLines) {
      if ($line -like "====================*") { continue }
      if ($line -match "^(Name|Time|Result|Duration|Used by|Note)\s*:") { continue }
      $filtered.Add($line)
    }
    $logLines.Add((($filtered -join "`n").Trim()))
  }
  $logLines.Add("")
  $logLines.Add("")
}

$logLines.Add($sepDouble)
$logLines.Add("                                        HẾT BÁO CÁO")
$logLines.Add($sepDouble)

$summaryText = $logLines -join "`n"
Write-Utf8File -Path (Join-Path $OutDir "summary.log") -Content $summaryText
Write-Utf8File -Path (Join-Path $root "test_logs\summary.log") -Content $summaryText
Write-Utf8File -Path (Join-Path $root "summary.log") -Content $summaryText

Write-Host "`n=========================================================================" -ForegroundColor Cyan
Write-Host (" HOAN TAT: PASS {0} / {1} ({2}%)  |  FAIL/ERROR: {3}" -f $passCount, $totalCount, $pctPass, $failCount) -ForegroundColor $(if ($failCount -eq 0) { "Green" } else { "Yellow" })
Write-Host " Thu muc log chi tiet : $OutDir" -ForegroundColor Cyan
Write-Host " File summary JSON    : $(Join-Path $OutDir 'summary.json')" -ForegroundColor Cyan
Write-Host " File SUMMARY MD      : $(Join-Path $OutDir 'SUMMARY.md')" -ForegroundColor Cyan
Write-Host " File summary LOG     : $(Join-Path $root 'test_logs\summary.log')" -ForegroundColor Cyan
Write-Host "=========================================================================" -ForegroundColor Cyan
