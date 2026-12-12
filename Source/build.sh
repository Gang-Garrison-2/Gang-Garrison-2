#!/bin/bash
# Linux/macOS counterpart of build.bat. Builds the executable with gm8-builder, so neither
# Game Maker 8 nor Wine is needed.
#
# SUMMARY:
# - Check prerequisites, downloading GmkSplitter, gm8-builder and the GM8 runner if they are missing
# - Delete and recreate build folder
# - Generate gmk (shipped in the zip as source)
# - Build and patch the executable with gm8-builder
# - Copy necessary files to build folder
# - Create zip (if 7z is installed)
#
# gm8-builder needs Game Maker 8.0's runner and DLL, which can't be redistributed in this
# repository. They come from GM8_DIR if it is set (a GM8.0 installation, or a copy of its
# rundata, dxdata, lib/ and extensions/), otherwise from an earlier Game Maker build of GG2
# at gm8-template.exe. If that is missing, the official v2.9.2 release's exe is downloaded
# from ganggarrison.com and used. Extensions always come from ../Extensions/*.gex.
#
# Environment:
#   GM8_DIR       Game Maker 8.0 installation (also enables linting the GML before building)
#   GM8_TEMPLATE  Template exe used when GM8_DIR is unset (default: gm8-template.exe)
#   GM8_BUILDER   Path to gm8-builder (default: ./gm8-builder, downloaded if missing)
#
# gmksplit.jar is downloaded to Source/ if missing as well. It needs Java.

set -e

GMKSPLIT_VERSION="V0.21"
GMKSPLIT_NAME="GmkSplitter.v0.21" # name of the zip and its folder
GMKSPLIT_SHA256="4418aede1315057828b5102e7e1345ef60fb65b370beb6650db9fcf70e675fe9"
GM8_BUILDER_VERSION="v0.2.0"
GM8_BUILDER_SHA256_LINUX_X64="f034f2eb07eb8c370bf6bf09c5c395c524ca7b256a7e6998fed5b3d8e97ae9fe"
GM8_BUILDER_SHA256_OSX_ARM64="ab690cbb3c81c3aeeecf2f98b886bd8e910538ea65a46d4d2461d6dc696f97c2"
TEMPLATE_URL="https://static.ganggarrison.com/Gang%20Garrison%202%20v2.9.2.zip"
TEMPLATE_SHA256="7eb15834a390278181fa2b5f1040074002cdeb4eb28f92057b05d79002d9d645" # of the exe inside

info()    { printf '[\e[94m*\e[0m] %s\n' "$1"; }
success() { printf '[\e[92m+\e[0m] %s\n' "$1"; }
warn()    { printf '[\e[93m-\e[0m] %s\n' "$1"; }
fail()    { printf '[\e[91m---\e[0m] %s\n' "$1"; exit 1; }

assert_exists() {
    [ -e "$1" ] || fail "$1 not found, aborting"
    success "$1 found"
}

sha256() {
    if command -v sha256sum > /dev/null; then sha256sum "$1" | cut -d' ' -f1
    else shasum -a 256 "$1" | cut -d' ' -f1
    fi
}

# download <url> <file>
download() {
    if command -v curl > /dev/null; then curl -fL --progress-bar -o "$2" "$1"
    elif command -v wget > /dev/null; then wget -q --show-progress -O "$2" "$1"
    else fail "curl or wget is required to download $1"
    fi
}

# unzip_member <zip> <path in zip> <destination>
unzip_member() {
    if command -v unzip > /dev/null; then unzip -p "$1" "$2" > "$3"
    elif command -v 7z > /dev/null; then 7z e -so "$1" "$2" > "$3"
    else fail "unzip or 7z is required to extract $1"
    fi
    [ -s "$3" ] || fail "$2 not found in $1"
}

# verify <file> <expected sha256>; deletes the file on a mismatch
verify() {
    local actual
    actual="$(sha256 "$1")"
    if [ "$actual" != "$2" ]; then
        rm -f "$1"
        fail "Checksum mismatch for $1 (expected $2, got $actual)"
    fi
}

get_gmksplit() {
    local zip="$tmp/gmksplit.zip"
    info "Downloading GmkSplitter $GMKSPLIT_VERSION..."
    download "https://github.com/Medo42/Gmk-Splitter/releases/download/$GMKSPLIT_VERSION/$GMKSPLIT_NAME.zip" "$zip"
    verify "$zip" "$GMKSPLIT_SHA256"
    unzip_member "$zip" "$GMKSPLIT_NAME/gmksplit.jar" gmksplit.jar
    success "GmkSplitter $GMKSPLIT_VERSION saved to Source/gmksplit.jar"
}

get_gm8_builder() {
    local platform hash
    case "$(uname -s)-$(uname -m)" in
        Linux-x86_64)  platform=linux-x64; hash="$GM8_BUILDER_SHA256_LINUX_X64" ;;
        Darwin-arm64)  platform=osx-arm64; hash="$GM8_BUILDER_SHA256_OSX_ARM64" ;;
        *) fail "No gm8-builder release for $(uname -s) $(uname -m): build it from https://github.com/kylelmoy/gm8-builder and set GM8_BUILDER" ;;
    esac
    local zip="$tmp/gm8-builder.zip"
    info "Downloading gm8-builder $GM8_BUILDER_VERSION..."
    download "https://github.com/kylelmoy/gm8-builder/releases/download/$GM8_BUILDER_VERSION/gm8-builder-$GM8_BUILDER_VERSION-$platform.zip" "$zip"
    verify "$zip" "$hash"
    unzip_member "$zip" "gm8-builder-$platform/gm8-builder" gm8-builder
    chmod +x gm8-builder
    success "gm8-builder $GM8_BUILDER_VERSION saved to Source/gm8-builder"
}

get_template() {
    local zip="$tmp/template.zip"
    info "No GM8_DIR or $GM8_TEMPLATE: downloading the Game Maker 8 runner from the GG2 v2.9.2 release..."
    info "(To use your own, set GM8_DIR to a Game Maker 8.0 installation, or GM8_TEMPLATE to an exe built by it)"
    download "$TEMPLATE_URL" "$zip"
    unzip_member "$zip" "Gang Garrison 2.exe" "$GM8_TEMPLATE"
    verify "$GM8_TEMPLATE" "$TEMPLATE_SHA256"
    success "Template saved to Source/$GM8_TEMPLATE"
}

cd "$(dirname "$(readlink -f "$0")")"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

# CHECK PREREQUISITES
command -v java > /dev/null || fail "Java is required to run gmksplit.jar"
[ -f "gmksplit.jar" ] || get_gmksplit

if [ -z "$GM8_BUILDER" ]; then
    GM8_BUILDER="./gm8-builder"
    [ -x "$GM8_BUILDER" ] || get_gm8_builder
fi
[ -x "$GM8_BUILDER" ] || fail "gm8-builder not found at $GM8_BUILDER"

if [ -n "$GM8_DIR" ]; then
    [ -d "$GM8_DIR" ] || fail "GM8_DIR $GM8_DIR not found"
    runner_source=(--gm8 "$GM8_DIR" --lint)
else
    if [ -n "$GM8_TEMPLATE" ]; then
        [ -f "$GM8_TEMPLATE" ] || fail "GM8_TEMPLATE $GM8_TEMPLATE not found"
    else
        GM8_TEMPLATE="gm8-template.exe"
        [ -f "$GM8_TEMPLATE" ] || get_template
    fi
    runner_source=(--template "$GM8_TEMPLATE")
fi

# RECREATE BUILD FOLDER
rm -rf build
mkdir build

# GENERATE GMK
info "Generating .gmk from git..."
java -Djava.awt.headless=true -jar gmksplit.jar --charset windows-1252 gg2 "build/Gang Garrison 2.gmk"
assert_exists "build/Gang Garrison 2.gmk"

# BUILD AND PATCH EXECUTABLE
info "Building executable..."
"$GM8_BUILDER" build gg2 "build/Gang Garrison 2.exe" "${runner_source[@]}" --extensions ../Extensions --gm8x-fix
assert_exists "build/Gang Garrison 2.exe"

# COPYING FILES: Text files
info "Copying text files..."
cp "../7zip.license.txt" "../How To Play.txt" "../miniupnp.license.txt" \
   "../MPL-2.0.txt" "../Readme.txt" "../sampleMapRotation.txt" build/

# COPYING FILES: Sources
info "Copying source files..."
mkdir build/Source
cp "../UUIDGenerator.html" ../Extensions/*.gex build/Source/
# ...also move gmk to Source subfolder
mv "build/Gang Garrison 2.gmk" build/Source/

# COPYING FILES: Music
info "Copying music files..."
cp -r ../Music build/Music

# CREATE ZIP
if command -v 7z > /dev/null; then
    rm -f build.zip
    (cd build && 7z a -tzip ../build.zip . > /dev/null)
    success "Created build.zip"
else
    warn "7z not found, skipping build.zip"
fi

success "Done"
