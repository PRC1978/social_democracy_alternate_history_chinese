[CmdletBinding()]
param(
    [string] $GameDir,
    [switch] $Restore,
    [switch] $Offline
)

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'common.ps1')

$bundledVersion = [version]'1.0.6'
$releaseRoot = 'https://github.com/PRC1978/social_democracy_alternate_history_chinese/releases'
$cache = Join-Path ([Environment]::GetFolderPath('LocalApplicationData')) 'SDAAH-zh\updates'
$archiveFiles = @('patch.ps1', 'common.ps1', 'steam-1.5.0-zh.delta.gz')
$maxPackageBytes = 16MB

function Receive-UpdateFile([uri] $Uri, [string] $Destination, [long] $MaxBytes) {
    $request = [Net.HttpWebRequest]::Create($Uri)
    $request.UserAgent = 'SDAAH-zh-updater/1'
    $request.Timeout = 10000
    $request.ReadWriteTimeout = 10000
    $response = $request.GetResponse()
    try {
        if ($response.ResponseUri.Scheme -ne 'https' -or $response.ContentLength -gt $MaxBytes) {
            throw '更新文件来源或大小不正确。'
        }
        $download = $response.GetResponseStream()
        try {
            $file = [IO.File]::Open($Destination, [IO.FileMode]::CreateNew)
            try {
                $buffer = New-Object byte[] 32768
                while (($read = $download.Read($buffer, 0, $buffer.Length)) -gt 0) {
                    if ($file.Length + $read -gt $MaxBytes) { throw '更新文件超出大小限制。' }
                    $file.Write($buffer, 0, $read)
                }
                if ($response.ContentLength -ge 0 -and $file.Length -ne $response.ContentLength) {
                    throw '更新文件下载不完整。'
                }
            } finally {
                $file.Dispose()
            }
        } finally {
            $download.Dispose()
        }
    } finally {
        $response.Dispose()
    }
}

function Read-UpdateManifest([string] $Path) {
    $manifest = [IO.File]::ReadAllText($Path) | ConvertFrom-Json
    if ($manifest.version -isnot [string] -or $manifest.version -notmatch '^\d{1,5}\.\d{1,5}\.\d{1,5}$' -or
        $manifest.sha256 -isnot [string] -or $manifest.sha256 -notmatch '^[a-f0-9]{64}$') {
        throw '更新信息格式不正确。'
    }
    $asset = "sdaah-steam-1.5.0-zh-v$($manifest.version)-windows.zip"
    if ($manifest.asset -cne $asset) { throw '更新包名称不正确。' }
    return [PSCustomObject]@{
        Version = [version] $manifest.version
        Asset = $asset
        Sha256 = $manifest.sha256
        Zip = Join-Path $cache "$($manifest.version)-$($manifest.sha256).zip"
    }
}

function Test-UpdatePackage($Update) {
    return (Test-Path -LiteralPath $Update.Zip -PathType Leaf) -and
        (Get-Item -LiteralPath $Update.Zip).Length -le $maxPackageBytes -and
        (Get-Sha256 $Update.Zip) -ceq $Update.Sha256
}

function Get-CachedUpdate {
    $candidates = foreach ($file in Get-ChildItem -LiteralPath $cache -Filter '*.json' -File -ErrorAction SilentlyContinue) {
        try {
            if ($file.Length -le 16KB) { Read-UpdateManifest $file.FullName }
        } catch {
            # An unreadable cache entry can be replaced on the next online check.
        }
    }
    foreach ($candidate in $candidates | Sort-Object Version -Descending) {
        if ($candidate.Version -gt $bundledVersion -and (Test-UpdatePackage $candidate)) { return $candidate }
    }
}

function Read-OnlineUpdate($CachedUpdate) {
    # Windows PowerShell 5.1 can default to older TLS settings on some systems.
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
    $nonce = [guid]::NewGuid().ToString('N')
    $metadata = Join-Path $cache "$nonce.manifest.tmp"
    $download = Join-Path $cache "$nonce.package.tmp"
    $replaceBackup = Join-Path $cache "$nonce.previous.tmp"
    try {
        Receive-UpdateFile "$releaseRoot/latest/download/update.json" $metadata 16KB
        $available = Read-UpdateManifest $metadata
        if ($available.Version -le $bundledVersion -or ($CachedUpdate -and $available.Version -le $CachedUpdate.Version)) {
            return $CachedUpdate
        }
        Write-Host "找到汉化补丁 v$($available.Version)，正在下载…"
        Receive-UpdateFile "$releaseRoot/download/steam-1.5.0-zh-v$($available.Version)/$($available.Asset)" $download $maxPackageBytes
        if ((Get-Sha256 $download) -cne $available.Sha256) { throw '更新包 SHA-256 校验失败。' }
        if (Test-Path -LiteralPath $available.Zip) {
            [IO.File]::Replace($download, $available.Zip, $replaceBackup)
        } else {
            [IO.File]::Move($download, $available.Zip)
        }
        $manifestPath = [IO.Path]::ChangeExtension($available.Zip, 'json')
        if (-not (Test-Path -LiteralPath $manifestPath)) {
            [IO.File]::Move($metadata, $manifestPath)
        }
        return $available
    } finally {
        foreach ($file in @($metadata, $download, $replaceBackup)) {
            if (Test-Path -LiteralPath $file -PathType Leaf) {
                Remove-Item -LiteralPath $file -Force -ErrorAction SilentlyContinue
            }
        }
    }
}

function Expand-Installer($Update, [string] $Destination) {
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    Add-Type -AssemblyName System.IO.Compression
    $archive = [IO.Compression.ZipFile]::OpenRead($Update.Zip)
    try {
        foreach ($name in $archiveFiles) {
            $part = $archive.GetEntry($name)
            if (-not $part -or $part.Length -gt $maxPackageBytes) { throw '更新包中的安装文件缺失或过大。' }
            [IO.Compression.ZipFileExtensions]::ExtractToFile($part, (Join-Path $Destination $name))
        }
    } finally {
        $archive.Dispose()
    }
}

$temporaryDirectory = $null
try {
    $selected = Get-CachedUpdate
    if (-not $Restore -and -not $Offline) {
        try {
            [IO.Directory]::CreateDirectory($cache) | Out-Null
            Write-Host '正在检查汉化更新…'
            $selected = Read-OnlineUpdate $selected
        } catch {
            Write-Host '暂时无法获取更新，继续使用已下载的补丁。'
        }
    }

    $installer = Join-Path $PSScriptRoot 'patch.ps1'
    if ($selected) {
        try {
            if (-not (Test-UpdatePackage $selected)) { throw '缓存更新包校验失败。' }
            $temporaryDirectory = Join-Path $cache ("run-" + [guid]::NewGuid().ToString('N'))
            [IO.Directory]::CreateDirectory($temporaryDirectory) | Out-Null
            Expand-Installer $selected $temporaryDirectory
            $installer = Join-Path $temporaryDirectory 'patch.ps1'
            Write-Host "使用已校验的补丁 v$($selected.Version)。"
        } catch {
            Write-Host '暂时无法使用缓存更新，继续使用随附的补丁。'
        }
    }

    if (-not $GameDir) { $GameDir = Find-GameDirectory $PSScriptRoot }
    $arguments = @{}
    if ($GameDir) { $arguments.GameDir = $GameDir }
    if ($Restore) { $arguments.Restore = $true }
    & $installer @arguments
    $result = $LASTEXITCODE
} catch {
    [Console]::Error.WriteLine($_.Exception.Message)
    $result = 1
} finally {
    if ($temporaryDirectory -and (Test-Path -LiteralPath $temporaryDirectory -PathType Container)) {
        foreach ($name in $archiveFiles) {
            $file = Join-Path $temporaryDirectory $name
            if (Test-Path -LiteralPath $file -PathType Leaf) {
                Remove-Item -LiteralPath $file -Force -ErrorAction SilentlyContinue
            }
        }
        Remove-Item -LiteralPath $temporaryDirectory -ErrorAction SilentlyContinue
    }
}
exit $result
