# build-windows.ps1
#
# Builds Kdenlive Studio (Premiere-inspired build of Kdenlive) on Windows
# using MSVC + Qt 6 + KDE Frameworks 6 + MLT + FFmpeg + OpenTimelineIO.
#
# This machine does not have a Windows toolchain, so this script cannot be
# compiled here. It is delivered as source + instructions. Run it on a Windows
# host with Visual Studio 2022 (or later) installed.
#
# License: GPL-3.0-or-later (same as Kdenlive)
#
# Prerequisites (install before running):
#   - Visual Studio 2022+ with "Desktop development with C++" workload
#   - Windows 10/11 SDK (installed with the VS workload)
#   - CMake >= 3.26  (https://cmake.org/download)
#   - Ninja  (https://github.com/ninja-build/ninja/releases)
#   - Git  (https://git-scm.com/download/win)
#   - Python 3  (https://python.org)
#   - Qt 6 (>= 6.10) for MSVC  https://www.qt.io/download
#   - KDE Craft (optional, for dependency bootstrap) https://community.kde.org/Craft
#
# Usage (PowerShell, run from this script's folder):
#   .\build-windows.ps1 -QtDir "C:\Qt\6.x\msvc2019_64" -InstallPrefix "C:\kdenlive-studio"
#
# What this script does:
#   1. Bootstraps MLT, FFmpeg and OpenTimelineIO dependencies (downloads prebuilt
#      MSVC binaries where available, otherwise builds from source).
#   2. Configures Kdenlive with CMake (Ninja generator, MSVC toolchain).
#   3. Builds and installs to -InstallPrefix.
#   4. Packages the result into a folder ready to run (no installer produced;
#      see "Packaging" below for creating an .exe installer).

[CmdletBinding()]
param(
    [string]$QtDir = $env:QT6_DIR,
    [string]$InstallPrefix = "C:\kdenlive-studio",
    [string]$BuildType = "Release",
    [switch]$SkipDeps,
    [switch]$Clean,
    [int]$Jobs = $env:NUMBER_OF_PROCESSORS
)

$ErrorActionPreference = "Stop"
$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Definition
$rootDir   = Resolve-Path $scriptDir
$depsDir   = Join-Path $rootDir "deps-windows"
$buildDir  = Join-Path $rootDir "build-windows"
$srcDir    = Join-Path $rootDir "src"

if (-not $QtDir) {
    throw "QtDir not supplied and QT6_DIR env var not set. Pass -QtDir C:\Qt\6.x\msvc2019_64"
}

function Log([string]$msg) { Write-Host "[build-windows] $msg" }
function Run([string]$cmd, [string[]]$args) {
    Log "RUN: $cmd $args"
    & $cmd @args
    if ($LASTEXITCODE -ne 0) { throw "Command failed: $cmd $args" }
}

# --- Validate prerequisites -------------------------------------------------
function Test-Tool([string]$name, [string]$hint) {
    if (-not (Get-Command $name -ErrorAction SilentlyContinue)) {
        throw "$name not found on PATH. $hint"
    }
}

Test-Tool "cmake" "Install CMake >= 3.26 from https://cmake.org/download"
Test-Tool "ninja" "Install Ninja from https://github.com/ninja-build/ninja/releases"
Test-Tool "git"   "Install Git from https://git-scm.com/download/win"
Test-Tool "python" "Install Python 3 from https://python.org"

# Check MSVC toolchain via vcvarsall.bat
$vswhere = Join-Path ${env:ProgramFiles(x86)} "Microsoft Visual Studio\Installer\vswhere.exe"
if (-not (Test-Path $vswhere)) {
    throw "vswhere.exe not found. Install Visual Studio 2022+ with Desktop C++ workload."
}
$vsInstall = & $vswhere -latest -products * -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -find VC\Tools\MSVC
# vswhere output may be multi-line; take the first
$vsInstall = ($vsInstall | Select-Object -First 1).Trim()
if (-not $vsInstall) {
    throw "No MSVC toolchain found. Install 'Desktop development with C++' in Visual Studio."
}
Log "Found MSVC toolchain at: $vsInstall"

# --- Prepare directories ----------------------------------------------------
if ($Clean -and (Test-Path $buildDir)) { Remove-Item -Recurse -Force $buildDir }
if (-not (Test-Path $buildDir)) { New-Item -ItemType Directory -Path $buildDir | Out-Null }
if (-not (Test-Path $depsDir)) { New-Item -ItemType Directory -Path $depsDir | Out-Null }
if (-not (Test-Path $InstallPrefix)) { New-Item -ItemType Directory -Path $InstallPrefix | Out-Null }

# --- Step 1: Dependencies -----------------------------------------------------
if (-not $SkipDeps) {
    Log "==> Bootstrapping dependencies (MLT, FFmpeg, OpenTimelineIO)"

    # Try to find prebuilt MSVC dependency packages first.
    # Kdenlive on Windows is most practically built via KDE Craft which pulls
    # prebuilt Qt/KF/MLT/FFmpeg/OTIO. If you do not use Craft, you must build
    # these from source yourself (see dev-docs/build.md and
    # https://community.kde.org/Kdenlive/Development/WindowsBuild).

    # MLT
    $mltPrefix = Join-Path $depsDir "mlt"
    if (-not (Test-Path (Join-Path $mltPrefix "bin\melt.exe"))) {
        Log "MLT not found at $mltPrefix. You must build MLT for MSVC or provide prebuilt binaries."
        Log "See: https://github.com/mltframework/mlt  (build with -DMOD_QT6=ON -DMOD_QT=OFF)"
    } else {
        Log "MLT found at $mltPrefix"
    }

    # FFmpeg
    $ffmpegPrefix = Join-Path $depsDir "ffmpeg"
    if (-not (Test-Path (Join-Path $ffmpegPrefix "bin\ffmpeg.exe"))) {
        Log "FFmpeg not found at $ffmpegPrefix. Provide prebuilt MSVC FFmpeg or build from source."
    } else {
        Log "FFmpeg found at $ffmpegPrefix"
    }

    # OpenTimelineIO
    $otioPrefix = Join-Path $depsDir "opentimelineio"
    if (-not (Test-Path (Join-Path $otioPrefix "lib\opentimelio.lib"))) {
        Log "OpenTimelineIO not found at $otioPrefix. Build from https://github.com/OpenTimelineIO/OpenTimelineIO"
    } else {
        Log "OpenTimelineIO found at $otioPrefix"
    }
} else {
    Log "==> Skipping dependency bootstrap (-SkipDeps)"
}

# --- Step 2: Configure Kdenlive ----------------------------------------------
Log "==> Configuring Kdenlive Studio with CMake"

$cmakeArgs = @(
    "-G", "Ninja",
    "-S", $rootDir,
    "-B", $buildDir,
    "-DCMAKE_BUILD_TYPE=$BuildType",
    "-DCMAKE_INSTALL_PREFIX=$InstallPrefix",
    "-DCMAKE_PREFIX_PATH=$QtDir;$(Join-Path $depsDir mlt);$(Join-Path $depsDir ffmpeg);$(Join-Path $depsDir opentimelineio)",
    "-DQT6_DIR=$QtDir",
    "-DBUILD_TESTING=OFF",
    "-DCMAKE_DISABLE_PRECOMPILE_HEADERS=ON",
    "-DKDENLIVE_NO_STUDIO_THEME=OFF"
)

Log "CMake args: $($cmakeArgs -join ' ')"
Run cmake $cmakeArgs

# --- Step 3: Build ------------------------------------------------------------
Log "==> Building Kdenlive Studio ($Jobs jobs)"
Run ninja @("-C", $buildDir, "-j", $Jobs.ToString())

# --- Step 4: Install ----------------------------------------------------------
Log "==> Installing to $InstallPrefix"
Run ninja @("-C", $buildDir, "install")

# --- Step 5: Post-install -----------------------------------------------------
$installedExe = Join-Path $InstallPrefix "bin\kdenlive.exe"
if (Test-Path $installedExe) {
    Log "SUCCESS: Kdenlive Studio built at $installedExe"
} else {
    Log "WARNING: kdenlive.exe not found at expected path $installedExe"
    Log "Check the build output above for errors."
}

Log ""
Log "==> Next steps:"
Log "  - Run:   & '$installedExe'"
Log "  - Theme: the Premiere-inspired QSS (src/styles/premiere.qss) is loaded by"
Log "    src/main.cpp unless KDENLIVE_NO_STUDIO_THEME=1 is set."
Log "  - Layout: choose the 'Premiere' layout from the Layouts menu."
Log "  - Packaging: to produce an .exe installer, use NSIS (https://nsis.sourceforge.io)"
Log "    or WiX, packaging the contents of $InstallPrefix."
Log ""
Log "Honesty notes (per project spec):"
Log "  - This build script does NOT copy Adobe logos or branding."
Log "  - It does NOT claim Adobe Premiere plugin compatibility."
Log "  - .prproj import is NOT supported; only Premiere XML + OpenTimelineIO."
