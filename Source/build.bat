@echo off
rem PrOF 2022

goto postsummary
    Builds the executable with gm8-builder, so Game Maker 8 itself is not needed.

    SUMMARY:
    - Check prerequisites, downloading GmkSplitter, gm8-builder and the GM8 runner if they are missing
    - Delete and recreate build folder
    - Generate gmk (shipped in the zip as source)
    - Build and patch the executable with gm8-builder
    - Copy necessary files to build folder
    - Create zip

    gm8-builder needs Game Maker 8.0's runner and DLL, which can't be redistributed in this
    repository. They come from GM8_DIR if it is set (a GM8.0 installation, or a copy of its
    rundata, dxdata, lib\ and extensions\), otherwise from an earlier Game Maker build of GG2
    at gm8-template.exe. If that is missing, the official v2.9.2 release's exe is downloaded
    from ganggarrison.com and used. Extensions always come from ..\Extensions\*.gex.

    Environment:
      GM8_DIR       Game Maker 8.0 installation (also enables linting the GML before building)
      GM8_TEMPLATE  Template exe used when GM8_DIR is unset (default: gm8-template.exe)
      GM8_BUILDER   Path to gm8-builder.exe (default: gm8-builder.exe, downloaded if missing)

    gmksplit.exe is downloaded to Source if missing as well. It needs Java.
:postsummary

setlocal

set "GMKSPLIT_VERSION=V0.21"
rem Name of the zip and its folder
set "GMKSPLIT_NAME=GmkSplitter.v0.21"
rem SHA256 of gmksplit.exe inside the release zip
set "GMKSPLIT_SHA256=6874d7be0cde2df236b3387ad2c9aba412fb893301eacfb44cdf25c7ac399f5f"
set "GM8_BUILDER_VERSION=v0.2.0"
rem SHA256 of gm8-builder.exe inside the release zip
set "GM8_BUILDER_SHA256=1a1771ea66bb3c6090d4c61d4c3789e9c7bca5d2665c73896cd1c3e2e237e45d"
set "TEMPLATE_URL=https://static.ganggarrison.com/Gang%%20Garrison%%202%%20v2.9.2.zip"
rem SHA256 of the exe inside the release zip
set "TEMPLATE_SHA256=7eb15834a390278181fa2b5f1040074002cdeb4eb28f92057b05d79002d9d645"

rem CHECK PREREQUISITES
if exist "gmksplit.exe" goto have_gmksplit
call :SUB_info "Downloading GmkSplitter %GMKSPLIT_VERSION%..."
set "DL_URL=https://github.com/Medo42/Gmk-Splitter/releases/download/%GMKSPLIT_VERSION%/%GMKSPLIT_NAME%.zip"
set "DL_MEMBER=%GMKSPLIT_NAME%/gmksplit.exe"
set "DL_DEST=gmksplit.exe"
set "DL_SHA256=%GMKSPLIT_SHA256%"
call :SUB_download_zip_member
call :SUB_assert_errorlevel_0 "Downloading GmkSplitter failed, aborting"
call :SUB_success "GmkSplitter %GMKSPLIT_VERSION% saved to Source\gmksplit.exe"
:have_gmksplit

if defined GM8_BUILDER goto have_builder
set "GM8_BUILDER=gm8-builder.exe"
if exist "%GM8_BUILDER%" goto have_builder
call :SUB_info "Downloading gm8-builder %GM8_BUILDER_VERSION%..."
set "DL_URL=https://github.com/kylelmoy/gm8-builder/releases/download/%GM8_BUILDER_VERSION%/gm8-builder-%GM8_BUILDER_VERSION%-win-x64.zip"
set "DL_MEMBER=gm8-builder-win-x64/gm8-builder.exe"
set "DL_DEST=%GM8_BUILDER%"
set "DL_SHA256=%GM8_BUILDER_SHA256%"
call :SUB_download_zip_member
call :SUB_assert_errorlevel_0 "Downloading gm8-builder failed, aborting"
call :SUB_success "gm8-builder %GM8_BUILDER_VERSION% saved to Source\%GM8_BUILDER%"
:have_builder
if not exist "%GM8_BUILDER%" (
    call :SUB_fail "gm8-builder not found at %GM8_BUILDER%"
    pause
    exit 1
)

if not defined GM8_DIR goto use_template
if not exist "%GM8_DIR%\" (
    call :SUB_fail "GM8_DIR %GM8_DIR% not found"
    pause
    exit 1
)
set RUNNER_SOURCE=--gm8 "%GM8_DIR%" --lint
goto have_runner

:use_template
if not defined GM8_TEMPLATE goto default_template
if not exist "%GM8_TEMPLATE%" (
    call :SUB_fail "GM8_TEMPLATE %GM8_TEMPLATE% not found"
    pause
    exit 1
)
goto template_ready
:default_template
set "GM8_TEMPLATE=gm8-template.exe"
if exist "%GM8_TEMPLATE%" goto template_ready
call :SUB_info "No GM8_DIR or %GM8_TEMPLATE%: downloading the Game Maker 8 runner from the GG2 v2.9.2 release..."
call :SUB_info "(To use your own, set GM8_DIR to a Game Maker 8.0 installation, or GM8_TEMPLATE to an exe built by it)"
set "DL_URL=%TEMPLATE_URL%"
set "DL_MEMBER=Gang Garrison 2.exe"
set "DL_DEST=%GM8_TEMPLATE%"
set "DL_SHA256=%TEMPLATE_SHA256%"
call :SUB_download_zip_member
call :SUB_assert_errorlevel_0 "Downloading the template failed, aborting"
call :SUB_success "Template saved to Source\%GM8_TEMPLATE%"
:template_ready
set RUNNER_SOURCE=--template "%GM8_TEMPLATE%"
:have_runner

rem RECREATE BUILD FOLDER
rmdir /S /Q build 2> nul
mkdir build

rem GENERATE GMK
call :SUB_info "Generating .gmk from git..."
gmksplit.exe --charset windows-1252 gg2 "build\Gang Garrison 2.gmk"
call :SUB_assert_exists "build\Gang Garrison 2.gmk"

rem BUILD AND PATCH EXECUTABLE
call :SUB_info "Building executable..."
"%GM8_BUILDER%" build gg2 "build\Gang Garrison 2.exe" %RUNNER_SOURCE% --extensions ..\Extensions --gm8x-fix
call :SUB_assert_errorlevel_0 "Building the executable failed, aborting"
call :SUB_assert_exists "build\Gang Garrison 2.exe"

rem COPYING FILES: Text files
call :SUB_info "Copying text files..."
copy "..\7zip.license.txt" build\
copy "..\How To Play.txt" build\
copy "..\miniupnp.license.txt" build\
copy "..\MPL-2.0.txt" build\
copy "..\Readme.txt" build\
copy "..\sampleMapRotation.txt" build\

rem COPYING FILES: Sources
call :SUB_info "Copying source files..."
mkdir build\Source
copy "..\UUIDGenerator.html" build\Source\
robocopy /njh /njs /ndl /nc /ns "..\Extensions" .\build\Source *.gex
rem ...also move gmk to Source subfolder
move "build\Gang Garrison 2.gmk" build\Source\

rem COPYING FILES: Music
call :SUB_info "Copying music files..."
robocopy /njh /njs /ndl /nc /ns "..\Music" .\build\Music

rem CREATE ZIP
rem use portable 7za in repository
"gg2\Included Files\7za.exe" a -tzip build.zip .\build\*

rem SUCCESS
call :SUB_success "Done"
pause
exit

rem --- SUBROUTINES ---

rem Downloads a zip, extracts one file from it and checks that file's SHA256.
rem Takes its input in variables rather than arguments, because CALL would expand the
rem %%20 in URLs a second time: DL_URL, DL_MEMBER (path inside the zip),
rem DL_DEST (relative to Source) and DL_SHA256.
:SUB_download_zip_member
    set "DL_DEST=%CD%\%DL_DEST%"
    powershell -NoProfile -ExecutionPolicy Bypass -Command ^
        "$ErrorActionPreference = 'Stop'; $ProgressPreference = 'SilentlyContinue';" ^
        "[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12;" ^
        "$zip = Join-Path $env:TEMP ('gg2-build-' + [guid]::NewGuid() + '.zip');" ^
        "try {" ^
        "  Invoke-WebRequest -UseBasicParsing -Uri $env:DL_URL -OutFile $zip;" ^
        "  Add-Type -AssemblyName System.IO.Compression.FileSystem;" ^
        "  $archive = [IO.Compression.ZipFile]::OpenRead($zip);" ^
        "  try {" ^
        "    $entry = $archive.GetEntry($env:DL_MEMBER);" ^
        "    if (-not $entry) { throw ($env:DL_MEMBER + ' not found in the zip') };" ^
        "    [IO.Compression.ZipFileExtensions]::ExtractToFile($entry, $env:DL_DEST, $true)" ^
        "  } finally { $archive.Dispose() }" ^
        "} finally { Remove-Item -ErrorAction SilentlyContinue $zip };" ^
        "$hash = (Get-FileHash -Algorithm SHA256 $env:DL_DEST).Hash;" ^
        "if ($hash -ne $env:DL_SHA256) { Remove-Item $env:DL_DEST; throw ('Checksum mismatch for ' + $env:DL_DEST + ': got ' + $hash) }"
    exit /B

:SUB_assert_exists
    if not exist "%~1" (
        call :SUB_fail "%~1 not found, aborting"
        pause
        exit 1
    )
    rem else found
    call :SUB_success "%~1 found"
    exit /B

:SUB_assert_errorlevel_0
    if errorlevel 1 (
        call :SUB_fail "%~1"
        pause
        exit 1
    )
    exit /B

:SUB_info
    echo [[94m*[0m] %~1
    exit /B
:SUB_success
    echo [[92m+[0m] %~1
    exit /B
:SUB_warn
    echo [[93m-[0m] %~1
    exit /B
:SUB_fail
    echo [[91m---[0m] %~1
    exit /B
