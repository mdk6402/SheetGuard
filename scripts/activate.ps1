# Use this shell only. Do not change the machine's default Node.js.
$moonBin = Join-Path $HOME '.moon\bin'
if (Test-Path -LiteralPath "$moonBin\moon.exe") {
    $env:Path = "$moonBin;$env:Path"
}
$node24 = Get-Command node.exe -All -ErrorAction SilentlyContinue |
    Where-Object { $_.Version.Major -eq 24 } | Select-Object -First 1
$hint = Join-Path $PSScriptRoot '..\private\node24.txt'
if (!$node24 -and (Test-Path -LiteralPath $hint)) {
    $candidate = (Get-Content -LiteralPath $hint -Encoding UTF8 -Raw).Trim()
    if ([IO.Path]::GetFileName($candidate) -eq 'node.exe' -and (Test-Path -LiteralPath $candidate)) {
        $node24 = Get-Command -Name $candidate -CommandType Application
    }
}
if (!$node24 -or $node24.Version.Major -ne 24) {
    throw 'Install Node.js 24 or put the absolute path to node.exe in private/node24.txt.'
}
$env:Path = "$(Split-Path -Parent $node24.Source);$env:Path"
moon version
node --version
