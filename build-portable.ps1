[CmdletBinding()]
param(
    [switch]$CoreOnly,
    [switch]$IncludeModels,
    [switch]$ReuseLocalVenv,
    [switch]$SkipFrontendBuild,
    [switch]$Zip,
    [string]$PythonVersion = '3.12.7'
)

$ErrorActionPreference = 'Stop'
Set-Location -LiteralPath $PSScriptRoot

if ($CoreOnly -and $IncludeModels) {
    throw 'Cannot combine -CoreOnly with -IncludeModels.'
}

$edition = if ($CoreOnly) { 'Core' } elseif ($IncludeModels) { 'Offline' } else { 'Full' }
$stageDir = Join-Path $PSScriptRoot "dist\PaperMind-$edition"
$cacheDir = Join-Path $PSScriptRoot 'packaging\cache'
$embedZip = Join-Path $cacheDir "python-$PythonVersion-embed-amd64.zip"
$embedUrl = "https://www.python.org/ftp/python/$PythonVersion/python-$PythonVersion-embed-amd64.zip"
$csc = 'C:\Windows\Microsoft.NET\Framework64\v4.0.30319\csc.exe'
$venvPython = Join-Path $PSScriptRoot '.venv\Scripts\python.exe'

if (!(Test-Path -LiteralPath $csc)) {
    throw "Missing Windows C# compiler at $csc"
}
if (!(Test-Path -LiteralPath $venvPython)) {
    throw 'Missing local .venv. Run .\setup.ps1 first before building portable packages.'
}

New-Item -ItemType Directory -Force -Path $cacheDir | Out-Null

Write-Host "[1/7] Generating PaperMind.ico..."
& $venvPython (Join-Path $PSScriptRoot 'packaging\make_icon.py')
if ($LASTEXITCODE -ne 0) { throw 'Icon generation failed' }
$iconPath = Join-Path $PSScriptRoot 'packaging\PaperMind.ico'

if (!$SkipFrontendBuild) {
    Write-Host "[2/7] Building frontend/dist..."
    $pnpm = Get-Command pnpm -ErrorAction SilentlyContinue
    if ($pnpm) {
        Push-Location (Join-Path $PSScriptRoot 'frontend')
        try { pnpm run build; if ($LASTEXITCODE -ne 0) { throw 'Frontend build failed' } }
        finally { Pop-Location }
    } else {
        npm.cmd run build --prefix (Join-Path $PSScriptRoot 'frontend')
        if ($LASTEXITCODE -ne 0) { throw 'Frontend build failed' }
    }
} else {
    Write-Host "[2/7] Reusing existing frontend/dist..."
}
if (!(Test-Path -LiteralPath (Join-Path $PSScriptRoot 'frontend\dist\index.html'))) {
    throw 'frontend/dist/index.html is missing.'
}

if (!(Test-Path -LiteralPath $embedZip)) {
    Write-Host "[3/7] Downloading Windows Embeddable Python $PythonVersion..."
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
    Invoke-WebRequest -Uri $embedUrl -OutFile $embedZip -UseBasicParsing
} else {
    Write-Host "[3/7] Using cached embeddable Python: $embedZip"
}

Write-Host "[4/7] Preparing staging folder: $stageDir"
if (Test-Path -LiteralPath $stageDir) {
    Remove-Item -LiteralPath $stageDir -Recurse -Force
}
$runtimePy = Join-Path $stageDir 'runtime\python'
$sitePackages = Join-Path $runtimePy 'Lib\site-packages'
New-Item -ItemType Directory -Force -Path $sitePackages | Out-Null

Expand-Archive -LiteralPath $embedZip -DestinationPath $runtimePy -Force

# Enable site-packages & PaperMind root in python312._pth
$pthFile = Get-ChildItem -Path $runtimePy -Filter 'python*._pth' | Select-Object -First 1
if (!$pthFile) { throw 'python*._pth not found inside embeddable Python.' }
$zipEntry = (Get-ChildItem -Path $runtimePy -Filter 'python*.zip' | Select-Object -First 1).Name
@(
    $zipEntry
    '.'
    'Lib\site-packages'
    '..\..'
    'import site'
) | Set-Content -LiteralPath $pthFile.FullName -Encoding ASCII

Write-Host "[5/7] Installing Python dependencies into embedded runtime ($edition)..."
if ($ReuseLocalVenv -and !$CoreOnly) {
    $srcSite = Join-Path $PSScriptRoot '.venv\Lib\site-packages'
    & robocopy $srcSite $sitePackages /E /MT:16 /NFL /NDL /NJH /NJS /NP /XD __pycache__ _pytest pytest pytest-* pip pip-* iniconfig iniconfig-* pluggy pluggy-* /XF *.pyc *.pyo | Out-Null
    if ($LASTEXITCODE -ge 8) { throw "robocopy failed for site-packages (exit $LASTEXITCODE)" }
} else {
    $lock = if ($CoreOnly) { 'backend\requirements-core.lock.txt' } else { 'backend\requirements.lock.txt' }
    & $venvPython -m pip install --no-compile --timeout 120 --retries 5 --target $sitePackages -r (Join-Path $PSScriptRoot $lock)
    if ($LASTEXITCODE -ne 0) { throw 'pip install into portable runtime failed' }
    Get-ChildItem -Path $sitePackages -Recurse -Directory -Filter '__pycache__' -ErrorAction SilentlyContinue | Remove-Item -Recurse -Force -ErrorAction SilentlyContinue
}

Write-Host "[6/7] Copying application code, frontend/dist, and compiling PaperMind.exe..."
$backendDest = Join-Path $stageDir 'backend'
& robocopy (Join-Path $PSScriptRoot 'backend') $backendDest /E /NFL /NDL /NJH /NJS /NP /XD __pycache__ /XF *.pyc *.pyo | Out-Null
if ($LASTEXITCODE -ge 8) { throw 'robocopy failed for backend' }

$distDest = Join-Path $stageDir 'frontend\dist'
& robocopy (Join-Path $PSScriptRoot 'frontend\dist') $distDest /E /NFL /NDL /NJH /NJS /NP | Out-Null
if ($LASTEXITCODE -ge 8) { throw 'robocopy failed for frontend/dist' }

foreach ($file in @('LICENSE', 'THIRD_PARTY.md', 'setup-models.py', 'setup-models-resumable.py')) {
    $src = Join-Path $PSScriptRoot $file
    if (Test-Path -LiteralPath $src) {
        Copy-Item -LiteralPath $src -Destination (Join-Path $stageDir $file) -Force
    }
}

if ($IncludeModels) {
    $modelsSrc = Join-Path $PSScriptRoot 'storage\models'
    if (Test-Path -LiteralPath $modelsSrc) {
        Write-Host 'Copying local Docling/formula model weights for offline edition...'
        & robocopy $modelsSrc (Join-Path $stageDir 'storage\models') /E /MT:8 /NFL /NDL /NJH /NJS /NP | Out-Null
        if ($LASTEXITCODE -ge 8) { throw 'robocopy failed for models' }
    }
}

# Compile native zero-console Win32 PaperMind.exe launcher with custom icon
$exeOut = Join-Path $stageDir 'PaperMind.exe'
& $csc /nologo /target:winexe /optimize+ "/win32icon:$iconPath" /reference:System.Windows.Forms.dll "/out:$exeOut" (Join-Path $PSScriptRoot 'packaging\launcher.cs')
if ($LASTEXITCODE -ne 0) { throw 'Failed to compile PaperMind.exe launcher' }

if (!$CoreOnly) {
    $bat = @'
@echo off
chcp 65001 >nul
cd /d "%~dp0"
echo ============================================================
echo   PaperMind - 下载 Docling 深度解析与公式识别模型（支持断点续传）
echo ============================================================
echo.
set PYTHONUTF8=1
set PYTHONNOUSERSITE=1
"runtime\python\python.exe" setup-models-resumable.py
echo.
pause
'@
    Set-Content -LiteralPath (Join-Path $stageDir 'setup-models.bat') -Value $bat -Encoding UTF8
}

$readme = @"
PaperMind Windows 便携版 ($edition)
==================================================

1. 直接双击 PaperMind.exe 即可启动独立桌面窗口（无需安装 Python 或 Node.js）。
2. 首次进入后，点击「⚙ 全局偏好设置」配置大模型 API Key（本机 DPAPI 加密保存）、解析偏好与 Obsidian 路径。
3. 本版本包含 Docling 深度解析运行环境：
   - 若尚未下载本地模型权重，可先双击 setup-models.bat 下载（约 2 GB，支持断点续传）；
   - 也可直接在「⚙ 全局偏好设置」中切换「快速原生提取」秒级解析使用。
4. 论文库、高亮、笔记和密钥保存在同级 storage\ 目录（若安装到只读系统目录则自动保存到 %LOCALAPPDATA%\PaperMind\storage）。
5. 关闭 PaperMind 窗口时，所有后台服务会自动安全退出。
"@
Set-Content -LiteralPath (Join-Path $stageDir '使用说明.txt') -Value $readme -Encoding UTF8

Write-Host "[7/7] Running live self-check on portable runtime..."
$embeddedPyExe = Join-Path $runtimePy 'python.exe'
$env:PYTHONNOUSERSITE = '1'
$env:PYTHONUTF8 = '1'
if ($CoreOnly) {
    & $embeddedPyExe -c "import fastapi, uvicorn, fitz, httpx, backend.app, backend.desktop; print('Embedded Core imports OK')"
} else {
    & $embeddedPyExe -c "import fastapi, uvicorn, fitz, httpx, torch, docling, backend.app, backend.desktop; print('Embedded Full imports OK (torch ' + torch.__version__ + ')')"
}
if ($LASTEXITCODE -ne 0) { throw 'Embedded runtime import self-check failed!' }

& $exeOut --check-only
if ($LASTEXITCODE -ne 0) { throw 'PaperMind.exe --check-only self-check failed!' }

# Clean probe storage created during self-check so distribution folder starts clean
$probeStorage = Join-Path $stageDir 'storage'
if (!$IncludeModels -and (Test-Path -LiteralPath $probeStorage)) {
    Remove-Item -LiteralPath $probeStorage -Recurse -Force
}

$sizeMb = [math]::Round(((Get-ChildItem -LiteralPath $stageDir -Recurse -File | Measure-Object Length -Sum).Sum / 1MB), 1)
Write-Host "Portable folder ready: $stageDir ($sizeMb MB)"

if ($Zip) {
    $zipPath = Join-Path $PSScriptRoot "dist\PaperMind-Windows-$edition.zip"
    if (Test-Path -LiteralPath $zipPath) { Remove-Item -LiteralPath $zipPath -Force }
    Write-Host "Compressing portable package to $zipPath ..."
    & $venvPython -c "import zipfile, pathlib, sys; src=pathlib.Path(sys.argv[1]); out=pathlib.Path(sys.argv[2]); zf=zipfile.ZipFile(out,'w',zipfile.ZIP_DEFLATED,compresslevel=6); [zf.write(p, pathlib.Path('PaperMind')/p.relative_to(src)) for p in src.rglob('*') if p.is_file()]; zf.close(); print(f'Archive created: {out} ({out.stat().st_size/1024/1024:.1f} MB)')" $stageDir $zipPath
    if ($LASTEXITCODE -ne 0) { throw 'ZIP creation failed!' }
}
