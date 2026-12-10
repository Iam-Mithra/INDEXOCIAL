param(
  [string]$BucketName = "indexocial-data"
)

$ErrorActionPreference = "Stop"

Write-Host "1/3 Generating assets/data_manifest.json..." -ForegroundColor Cyan
dart run scripts/generate_data_manifest.dart

Write-Host "2/3 Uploading JSON datasets, RSS catalog, and manifest to R2 bucket '$BucketName'..." -ForegroundColor Cyan
Get-ChildItem -Path "assets" -Filter "*.json" -File | ForEach-Object {
  $key = "assets/$($_.Name)"
  Write-Host "  -> $key"
  npx wrangler r2 object put "$BucketName/$key" --file="$($_.FullName)" --content-type="application/json; charset=utf-8" --remote
}

if (Test-Path "Privacy_policy.md") {
  Write-Host "  -> Privacy_policy.md"
  npx wrangler r2 object put "$BucketName/Privacy_policy.md" --file="Privacy_policy.md" --content-type="text/markdown; charset=utf-8" --remote
}

Write-Host "3/3 Uploading PDF guides to R2 bucket '$BucketName'..." -ForegroundColor Cyan
if (Test-Path "assets/Guides") {
  Get-ChildItem -Path "assets/Guides" -Filter "*.pdf" -File | ForEach-Object {
    $key = "assets/Guides/$($_.Name)"
    Write-Host "  -> $key"
    npx wrangler r2 object put "$BucketName/$key" --file="$($_.FullName)" --content-type="application/pdf" --remote
  }
}

Write-Host "Done! All datasets and PDF guides are live on Cloudflare R2 ($BucketName)." -ForegroundColor Green
