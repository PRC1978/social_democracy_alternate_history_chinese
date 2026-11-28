[CmdletBinding()]
param(
    [string] $GameDir,
    [switch] $Restore
)

$ErrorActionPreference = 'Stop'
$originalHash = 'e90c4338be1e6e0d084d3cff5438519c18745633b4e65340f6df7fa8b97400e3'
$localizedHash = '39b8fe65d6c971a661491802c05ef837ebd6d9ecc3b9efe4619e382fd27a838d'
$deltaHash = '389a33ab6c30caeb432d5795395c64a145f787a93b2cc580052514b5ad66c818'
$expectedSize = 115653599L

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

function Find-GameDirectory {
    $candidates = @((Get-Location).Path, $PSScriptRoot, (Split-Path -Parent $PSScriptRoot))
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

function Expand-Patch([string] $Source, [string] $Delta, [string] $Destination) {
    $buffer = New-Object byte[] (1024 * 1024)
    $original = [IO.File]::OpenRead($Source)
    try {
        $compressed = [IO.File]::OpenRead($Delta)
        try {
            $gzip = New-Object IO.Compression.GZipStream($compressed, [IO.Compression.CompressionMode]::Decompress)
            try {
                $reader = New-Object IO.BinaryReader($gzip)
                $output = [IO.File]::Open($Destination, [IO.FileMode]::CreateNew)
                try {
                    if ([Text.Encoding]::ASCII.GetString($reader.ReadBytes(7)) -cne 'SDAZH01') {
                        throw '补丁文件格式不正确。'
                    }
                    while (($operation = $reader.ReadByte()) -ne 255) {
                        if ($operation -eq 0) {
                            $offset = $reader.ReadInt64()
                            $remaining = [long] $reader.ReadUInt32()
                            if ($offset -lt 0 -or $offset -gt ($original.Length - $remaining)) {
                                throw '补丁文件的数据范围不正确。'
                            }
                            $original.Position = $offset
                            $inputStream = $original
                        } elseif ($operation -eq 1) {
                            $remaining = [long] $reader.ReadUInt32()
                            $inputStream = $gzip
                        } else {
                            throw '补丁文件含有未知指令。'
                        }
                        if ($remaining -gt ($expectedSize - $output.Length)) {
                            throw '补丁生成的资源包长度超出预期。'
                        }
                        while ($remaining -gt 0) {
                            $count = $inputStream.Read($buffer, 0, [int] [Math]::Min($buffer.Length, $remaining))
                            if ($count -eq 0) { throw '补丁数据意外结束。' }
                            $output.Write($buffer, 0, $count)
                            $remaining -= $count
                        }
                    }
                    if ($output.Length -ne $expectedSize -or $gzip.ReadByte() -ne -1) {
                        throw '补丁生成的资源包长度不正确。'
                    }
                } finally {
                    $output.Dispose()
                }
            } finally {
                $gzip.Dispose()
            }
        } finally {
            $compressed.Dispose()
        }
    } finally {
        $original.Dispose()
    }
}

try {
    if (-not $GameDir) { $GameDir = Find-GameDirectory }
    if (-not $GameDir) {
        $GameDir = (Read-Host '未自动找到游戏。请粘贴 Steam 的「浏览本地文件」打开的游戏目录').Trim().Trim('"')
    }
    if (-not $GameDir) { throw '未指定游戏目录。' }
    $archive = Join-Path $GameDir 'resources\app.asar'
    if (-not (Test-Path -LiteralPath $archive -PathType Leaf)) {
        throw "找不到游戏资源包：$archive"
    }
    $archive = (Get-Item -LiteralPath $archive).FullName
    $backup = Join-Path (Split-Path -Parent $archive) 'app.asar.zh-original'
    $currentHash = Get-Sha256 $archive
    $previousPatchHashes = @(
        'c259990677ad9c811e327737be068498c43d3ac2754102b67beeef1424c62361',
        '6a6393a0c13c98ceded5d75d33d24dd51adfc1dae8d0d05d2cd23a0450fb3191',
        'bd7c54087236cde34d9cea46638708a8b993ab59a37b0df3699bad6407e0dbc1'
    )
    $upgrade = $currentHash -in $previousPatchHashes
    $backupMatches = (Test-Path -LiteralPath $backup -PathType Leaf) -and (Get-Sha256 $backup) -eq $originalHash
    if ($Restore -and $currentHash -eq $originalHash) {
        Write-Host '当前已是 Steam 原版。'
        exit 0
    }
    if (-not $Restore -and $currentHash -eq $localizedHash) {
        Write-Host '简体中文补丁已安装。'
        exit 0
    }
    if ($Restore -and (($currentHash -ne $localizedHash -and -not $upgrade) -or -not $backupMatches)) {
        throw '当前版本或备份与补丁不匹配。可以通过 Steam 验证游戏文件完整性来恢复。'
    }
    if (-not $Restore -and $upgrade -and -not $backupMatches) {
        throw '发现旧版汉化，但没有匹配的原版备份。请在 Steam 验证游戏文件完整性，然后重新运行安装。'
    }
    if (-not $Restore -and $currentHash -ne $originalHash -and -not $upgrade) {
        throw '当前资源包与 Windows Steam 1.5.0（Build 25972762）不匹配。'
    }
    $gameExe = Join-Path (Split-Path -Parent (Split-Path -Parent $archive)) 'social_democracy_alternate_history.exe'
    $runningGame = Get-Process -Name 'social_democracy_alternate_history' -ErrorAction SilentlyContinue |
        Where-Object { -not $_.Path -or $_.Path -eq $gameExe }
    if ($runningGame) {
        throw '请先关闭游戏，再运行补丁。'
    }

    $operationId = [guid]::NewGuid().ToString('N')
    $temp = "$archive.zh-$operationId.tmp"
    $backupTemp = "$backup.$operationId.tmp"
    try {
        if ($Restore) {
            [IO.File]::Copy($backup, $temp)
            if ((Get-Sha256 $temp) -ne $originalHash) { throw '备份校验失败。' }
        } else {
            $delta = Join-Path $PSScriptRoot 'steam-1.5.0-zh.delta.gz'
            if (-not (Test-Path -LiteralPath $delta -PathType Leaf) -or (Get-Sha256 $delta) -ne $deltaHash) {
                throw '补丁数据缺失或损坏。请重新下载并解压整个 ZIP。'
            }
            if ((Test-Path -LiteralPath $backup) -and (Get-Sha256 $backup) -ne $originalHash) {
                throw '游戏目录中已有不匹配的备份。请先把该备份移出游戏目录。'
            }
            $patchSource = if ($upgrade) { $backup } else { $archive }
            Expand-Patch $patchSource $delta $temp
            if ((Get-Sha256 $temp) -ne $localizedHash) { throw '生成的中文资源包校验失败。' }
            if (-not (Test-Path -LiteralPath $backup)) {
                [IO.File]::Copy($archive, $backupTemp)
                if ((Get-Sha256 $backupTemp) -ne $originalHash) { throw '原版备份校验失败。' }
                [IO.File]::Move($backupTemp, $backup)
            }
        }
        if ((Get-Sha256 $archive) -ne $currentHash) { throw '游戏文件在操作期间已变化，请暂停 Steam 更新后重试。' }
        [IO.File]::Replace($temp, $archive, $backupTemp)
    } finally {
        foreach ($file in @($temp, $backupTemp)) {
            if (Test-Path -LiteralPath $file) {
                Remove-Item -LiteralPath $file -Force -ErrorAction SilentlyContinue
            }
        }
    }
    if ($Restore) {
        Write-Host '已恢复 Steam 原版。'
    } else {
        Write-Host '简体中文补丁已安装。请从 Steam 启动游戏。'
    }
    exit 0
} catch {
    [Console]::Error.WriteLine($_.Exception.Message)
    exit 1
}
