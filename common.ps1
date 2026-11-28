function Get-Sha256([string] $Path) {
    $sha256 = [Security.Cryptography.SHA256]::Create()
    try {
        $inputFile = [IO.File]::OpenRead($Path)
        try {
            return [BitConverter]::ToString($sha256.ComputeHash($inputFile)).Replace('-', '').ToLowerInvariant()
        } finally {
            $inputFile.Dispose()
        }
    } finally {
        $sha256.Dispose()
    }
}

function Find-GameDirectory([string] $PackageDirectory) {
    $candidates = @((Get-Location).Path, $PackageDirectory, (Split-Path -Parent $PackageDirectory))
    $steam = Get-ItemProperty -LiteralPath 'HKCU:\Software\Valve\Steam' -Name SteamPath -ErrorAction SilentlyContinue
    if ($steam -and $steam.SteamPath) {
        $libraries = @($steam.SteamPath)
        $libraryIndex = Join-Path $steam.SteamPath 'steamapps\libraryfolders.vdf'
        if (Test-Path -LiteralPath $libraryIndex -PathType Leaf) {
            foreach ($entry in [regex]::Matches([IO.File]::ReadAllText($libraryIndex), '"path"\s+"([^"]+)"')) {
                $libraries += $entry.Groups[1].Value.Replace('\\', '\')
            }
        }
        foreach ($library in $libraries) {
            $candidates += Join-Path $library 'steamapps\common\Social Democracy An Alternate History'
        }
    }
    foreach ($candidate in $candidates) {
        if ($candidate -and (Test-Path -LiteralPath (Join-Path $candidate 'resources\app.asar') -PathType Leaf) -and
            (Test-Path -LiteralPath (Join-Path $candidate 'social_democracy_alternate_history.exe') -PathType Leaf)) {
            return $candidate
        }
    }
}
