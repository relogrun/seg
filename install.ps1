# segd one-line installer & updater for Windows (PowerShell)
# Usage:
#   irm https://raw.githubusercontent.com/relogrun/segd/main/install.ps1 | iex
# Optional env vars: $env:SEGD_REPO, $env:SEGD_VERSION, $env:SEGD_INSTALL_DIR, $env:SEGD_CHECK, $env:SEGD_FORCE

& {
    $ErrorActionPreference = "Stop"
    $ProgressPreference = "SilentlyContinue"

    try {
        [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
    } catch {
        # Ignore on runtimes where ServicePointManager is managed by OS defaults
    }

    if (-not [Environment]::Is64BitOperatingSystem) {
        throw "segd install: 64-bit Windows is required"
    }

    $Repo = if ($env:SEGD_REPO) { $env:SEGD_REPO } else { "relogrun/segd" }
    $Version = if ($env:SEGD_VERSION) { $env:SEGD_VERSION } else { "latest" }
    $CheckOnly = ($env:SEGD_CHECK -eq "1")
    $Force = ($env:SEGD_FORCE -eq "1")
    $InstallDir = if ($env:SEGD_INSTALL_DIR) {
        $env:SEGD_INSTALL_DIR
    } elseif ($env:LOCALAPPDATA) {
        Join-Path $env:LOCALAPPDATA "segd\bin"
    } else {
        throw "segd install: LOCALAPPDATA is not set; specify `$env:SEGD_INSTALL_DIR"
    }
    $Target = "x86_64-pc-windows-msvc"

    if ($Repo -notmatch '^[A-Za-z0-9._-]+/[A-Za-z0-9._-]+$' -or $Repo -match '\.\.') {
        throw "segd install: invalid SEGD_REPO '$Repo' (expected owner/repo)"
    }

    if ($Version -eq "latest") {
        $LatestUrl = "https://github.com/$Repo/releases/latest"
        $ResolvedLocation = $null
        try {
            $Req = [System.Net.HttpWebRequest]::Create($LatestUrl)
            $Req.Method = "HEAD"
            $Req.AllowAutoRedirect = $false
            $Resp = $Req.GetResponse()
            try {
                $ResolvedLocation = $Resp.Headers["Location"]
            } finally {
                $Resp.Close()
            }
        } catch [System.Net.WebException] {
            if ($_.Exception.Response) {
                $ResolvedLocation = $_.Exception.Response.Headers["Location"]
                $_.Exception.Response.Close()
            }
        }

        if ($ResolvedLocation -and ($ResolvedLocation -match '/releases/tag/([^/?#]+)')) {
            $Version = $Matches[1]
        } else {
            $Release = Invoke-RestMethod -Uri "https://api.github.com/repos/$Repo/releases/latest" -UseBasicParsing
            $Version = $Release.tag_name
        }

        if (-not $Version -or $Version -eq "latest") {
            throw "segd install: could not resolve latest release tag for $Repo (set `$env:SEGD_VERSION = 'v0.1.0')"
        }
    }

    if ($Version -notmatch '^[A-Za-z0-9._-]+$' -or $Version -match '\.\.') {
        throw "segd install: invalid SEGD_VERSION '$Version'"
    }

    $DestPath = Join-Path $InstallDir "segd.exe"
    $ExistingBin = $null
    if (Test-Path -Path $DestPath -PathType Leaf) {
        $ExistingBin = $DestPath
    } elseif ($CheckOnly) {
        $Cmd = Get-Command segd -ErrorAction SilentlyContinue
        if ($Cmd) { $ExistingBin = $Cmd.Source }
    }

    $InstalledVer = $null
    if ($ExistingBin) {
        try {
            $RawOut = (& $ExistingBin --version 2>$null | Select-Object -First 1)
            if ($RawOut -and ($RawOut -match '^\S+\s+(\S+)')) {
                $v = $Matches[1]
                $InstalledVer = if ($v.StartsWith("v")) { $v } else { "v$v" }
            }
        } catch {
            $InstalledVer = $null
        }
    }

    if ($CheckOnly) {
        if (-not $InstalledVer) {
            Write-Host "segd is not installed (latest: $Version)"
        } elseif ($InstalledVer -eq $Version) {
            Write-Host "segd $Version is up to date ($ExistingBin)"
        } else {
            Write-Host "Update available: $InstalledVer -> $Version ($ExistingBin)"
        }
        return
    }

    if ((-not $Force) -and (Test-Path -Path $DestPath -PathType Leaf) -and ($InstalledVer -eq $Version)) {
        Write-Host "segd $Version is already up to date ($DestPath)"
        return
    }

    $Archive = "segd-$Version-$Target.zip"
    $BaseUrl = "https://github.com/$Repo/releases/download/$Version"
    $TmpDir = Join-Path ([System.IO.Path]::GetTempPath()) ("segd-install-" + [System.Guid]::NewGuid().ToString("N"))
    New-Item -ItemType Directory -Path $TmpDir -Force | Out-Null

    try {
        $ArchivePath = Join-Path $TmpDir $Archive
        $SumsPath = Join-Path $TmpDir "SHA256SUMS"

        if ($InstalledVer -and ($InstalledVer -ne $Version)) {
            Write-Host "Upgrading segd $InstalledVer -> $Version ($Target)..."
        } else {
            Write-Host "Downloading segd $Version ($Target)..."
        }
        Invoke-WebRequest -Uri "$BaseUrl/$Archive" -OutFile $ArchivePath -UseBasicParsing
        Invoke-WebRequest -Uri "$BaseUrl/SHA256SUMS" -OutFile $SumsPath -UseBasicParsing

        $Expected = $null
        foreach ($Line in (Get-Content -Path $SumsPath)) {
            $Trimmed = $Line.Trim()
            if (-not $Trimmed) { continue }
            $Parts = $Trimmed -split '\s+', 2
            if ($Parts.Length -eq 2) {
                $FileName = $Parts[1].Trim().TrimStart('*')
                if ($FileName -eq $Archive) {
                    $Expected = $Parts[0].ToLowerInvariant()
                    break
                }
            }
        }
        if (-not $Expected -or $Expected -notmatch '^[0-9a-f]{64}$') {
            throw "segd install: valid checksum for '$Archive' not found in SHA256SUMS"
        }

        $Actual = (Get-FileHash -Path $ArchivePath -Algorithm SHA256).Hash.ToLowerInvariant()
        if ($Actual -ne $Expected) {
            throw "segd install: checksum mismatch for ${Archive}: expected $Expected, got $Actual"
        }

        $ExtractDir = Join-Path $TmpDir "extract"
        Expand-Archive -Path $ArchivePath -DestinationPath $ExtractDir -Force
        $BinSrc = Join-Path $ExtractDir "segd.exe"
        if (-not (Test-Path -Path $BinSrc -PathType Leaf)) {
            throw "segd install: archive did not contain 'segd.exe'"
        }

        New-Item -ItemType Directory -Path $InstallDir -Force | Out-Null
        Copy-Item -Path $BinSrc -Destination $DestPath -Force

        $NormDir = $InstallDir.TrimEnd('\')
        $UserPath = [Environment]::GetEnvironmentVariable("Path", "User")
        $UserEntries = @()
        if ($UserPath) {
            $UserEntries = $UserPath -split ';' | Where-Object { $_.Trim() -ne '' }
        }
        $InUserPath = $false
        foreach ($Entry in $UserEntries) {
            if ($Entry.Trim().TrimEnd('\') -ieq $NormDir) {
                $InUserPath = $true
                break
            }
        }
        if (-not $InUserPath) {
            $NewUserPath = (($UserEntries + $InstallDir) -join ';')
            [Environment]::SetEnvironmentVariable("Path", $NewUserPath, "User")
            Write-Host "Added $InstallDir to your User PATH."
        }

        $ProcEntries = ($env:Path -split ';') | Where-Object { $_.Trim() -ne '' }
        $InProcPath = $false
        foreach ($Entry in $ProcEntries) {
            if ($Entry.Trim().TrimEnd('\') -ieq $NormDir) {
                $InProcPath = $true
                break
            }
        }
        if (-not $InProcPath) {
            $env:Path = "$InstallDir;$env:Path"
        }

        Write-Host "Installed segd to $DestPath"
        & $DestPath --version
    } finally {
        Remove-Item -Path $TmpDir -Recurse -Force -ErrorAction SilentlyContinue
    }
}
