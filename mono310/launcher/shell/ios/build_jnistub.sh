#!/usr/bin/env bash
# Newly authored. Builds launcher/tools/jnistub.cs as a .NET Framework 4.7.2 program (jnistub.exe + Mono.Cecil.dll) that the
# Unity editor's own Mono runs during the iOS build (Recompile310Build: IUnityLinkerProcessor.OnBeforeRun), so the game's
# Android-only Java calls are stubbed before IL2CPP converts the assemblies. Needs the .NET SDK. Usage: build_jnistub.sh <out dir>
set -euo pipefail
OUT=${1:?usage: build_jnistub.sh <output dir>}
HERE=$(cd "$(dirname "$0")" && pwd)
WORK=${TFTF_WORK:-/tmp}/jnistub-net472
rm -rf "$WORK"; mkdir -p "$WORK"
grep -v '^#:' "$HERE/../../tools/jnistub.cs" > "$WORK/Program.cs"
cat > "$WORK/jnistub.csproj" <<'P'
<Project Sdk="Microsoft.NET.Sdk">
  <PropertyGroup>
    <OutputType>Exe</OutputType>
    <TargetFramework>net472</TargetFramework>
    <LangVersion>latest</LangVersion>
    <EnableDefaultCompileItems>false</EnableDefaultCompileItems>
    <AssemblyName>jnistub</AssemblyName>
  </PropertyGroup>
  <ItemGroup>
    <PackageReference Include="Mono.Cecil" Version="0.11.6" />
    <PackageReference Include="Microsoft.NETFramework.ReferenceAssemblies" Version="1.0.3" PrivateAssets="all" />
    <Compile Include="Program.cs" />
  </ItemGroup>
</Project>
P
DOTNET=${DOTNET:-$(command -v dotnet || echo "$HOME/.dotnet/dotnet")}
"$DOTNET" build "$WORK/jnistub.csproj" -c Release -o "$WORK/out" -nologo -v q
mkdir -p "$OUT"
cp "$WORK/out/jnistub.exe" "$WORK/out/Mono.Cecil.dll" "$OUT/"
echo "$OUT"
