# Forwarding shim: installer moved to https://aaradhyadt.github.io/downloader/install.ps1
Write-Host "Redirecting to https://aaradhyadt.github.io/downloader/install.ps1 ..." -ForegroundColor Cyan
Invoke-RestMethod -Uri "https://aaradhyadt.github.io/downloader/install.ps1" | Invoke-Expression
