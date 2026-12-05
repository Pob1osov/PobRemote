# 交叉编译 PobR Android 原生串流库（mcc + AMediaCodec）。
# 产物：build-android\<abi>\libpobr_stream.so，并复制到 PobRemote_M 的 jniLibs。
# 用法：pwsh -File E:\POBR\_native\pobr_stream\build_android.ps1
param(
    [string[]]$Abis = @('x86_64', 'arm64-v8a'),
    [string]$Configuration = 'Release'
)

$ErrorActionPreference = 'Stop'

$Root      = 'E:\POBR\_native\pobr_stream'
$Ndk       = 'E:\POBR\AndroidSdk\ndk\28.2.13676358'
$Cmake     = 'E:\POBR\AndroidSdk\cmake\3.22.1\bin\cmake.exe'
$Ninja     = 'E:\POBR\AndroidSdk\cmake\3.22.1\bin\ninja.exe'
$JniLibs   = 'E:\POBR\PobRemote_M\android\app\src\main\jniLibs'
$BuildRoot = Join-Path $Root 'build-android'
$Toolchain = Join-Path $Ndk 'build\cmake\android.toolchain.cmake'

foreach ($path in @($Cmake, $Ninja, $Toolchain)) {
    if (-not (Test-Path $path)) { throw "missing: $path" }
}

foreach ($abi in $Abis) {
    $buildDir = Join-Path $BuildRoot $abi
    Write-Host "=== configuring $abi ==="
    $cfgArgs = @(
        '-S', (Join-Path $Root 'android'),
        '-B', $buildDir,
        '-G', 'Ninja',
        "-DCMAKE_TOOLCHAIN_FILE=$Toolchain",
        "-DANDROID_ABI=$abi",
        '-DANDROID_PLATFORM=android-24',
        "-DCMAKE_BUILD_TYPE=$Configuration",
        "-DCMAKE_MAKE_PROGRAM=$Ninja"
    )
    & $Cmake @cfgArgs | Out-Host
    if ($LASTEXITCODE -ne 0) { throw "cmake configure failed for $abi" }

    Write-Host "=== building $abi ==="
    & $Cmake --build $buildDir --config $Configuration | Out-Host
    if ($LASTEXITCODE -ne 0) { throw "cmake build failed for $abi" }

    $so = Get-ChildItem -Path $buildDir -Filter 'libpobr_stream.so' -Recurse | Select-Object -First 1
    if ($null -eq $so) { throw "libpobr_stream.so not produced for $abi" }

    $destDir = Join-Path $JniLibs $abi
    New-Item -ItemType Directory -Force -Path $destDir | Out-Null
    Copy-Item $so.FullName (Join-Path $destDir 'libpobr_stream.so') -Force
    Write-Host "=== $abi -> $destDir ($($so.Length) bytes) ==="
}

Write-Host 'done'
