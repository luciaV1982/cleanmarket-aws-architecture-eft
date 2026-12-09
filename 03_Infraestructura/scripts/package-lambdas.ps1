$ErrorActionPreference = "Stop"

$root = (Resolve-Path "$PSScriptRoot\..\..").Path
$source = Join-Path $root "02_Codigo\desarrolloappEFT\lambda"
$dist = Join-Path $root "03_Infraestructura\lambda-packages"

New-Item -ItemType Directory -Force -Path $dist | Out-Null

$functions = @(
    "procesar-carrito",
    "crear-orden",
    "procesar-orden"
)

foreach ($fn in $functions) {

    Write-Host "`n=== Empaquetando $fn ===" -ForegroundColor Cyan

    Push-Location (Join-Path $source $fn)

    try {
        npm.cmd ci --omit=dev --no-audit --no-fund

        if ($LASTEXITCODE -ne 0) {
            throw "Error instalando dependencias de $fn"
        }

        $zip = Join-Path $dist "$fn.zip"

        Compress-Archive `
            -Path index.js, package.json, package-lock.json, node_modules `
            -DestinationPath $zip `
            -Force

        Write-Host "Paquete creado: $fn.zip" -ForegroundColor Green
    }
    finally {
        Pop-Location
    }
}

Write-Host "`n=== PAQUETES GENERADOS ===" -ForegroundColor Cyan

Get-ChildItem $dist -File |
    Select-Object Name, Length