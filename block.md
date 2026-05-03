نخش بقا في الموضوع، وهي طريقة لحجب المواقع الإباحية: الطريقة ببساطة
1. نزل الملف النصي  من [اللينك دا](https://github.com/Omar-M-Shaheen/tatahher/blob/main/final.txt)
2. افتح ال powershell كـ administrator، اللي هو `run as administrator`، اكتب في السيرش بتاع الويندوز `cmd` اللي هيطلعلك دوس عليه `Right Click` وبعدين دوس `Run As Administrator`
3. خد الكود دا نسخ واعمله لصق في ال cmd اللي انت لسه فاتحه

```powershell
# 1. Path to your newly optimized 10k list
$domainListPath = "C:\path\to\optimized_adult_list.txt" 
$hostsFilePath = "$env:SystemRoot\System32\drivers\etc\hosts"

Write-Host "Reading optimized 10k domain list..." -ForegroundColor Cyan

if (-Not (Test-Path $domainListPath)) {
    Write-Host "Error: Could not find the domain text file at $domainListPath" -ForegroundColor Red
    return
}

# Read the text file
$domains = Get-Content -Path $domainListPath

# Check if we already added a block to avoid duplicating 10,000 lines
$isAlreadyBlocked = Select-String -Path $hostsFilePath -Pattern "### Active Adult Domains Block ###" -Quiet

if ($isAlreadyBlocked) {
    Write-Host "The blocklist is already installed in your hosts file." -ForegroundColor Yellow
} else {
    Write-Host "Formatting $($domains.Count) entries for lightning-fast blocking..." -ForegroundColor Cyan
    
    # Create a high-speed memory list
    $blockedEntries = [System.Collections.Generic.List[string]]::new($domains.Count + 2)
    $blockedEntries.Add("`r`n### Active Adult Domains Block ###")
    
    # Route all 10,000 bad domains into a black hole (0.0.0.0)
    foreach ($domain in $domains) {
        if (![string]::IsNullOrWhiteSpace($domain)) {
            $blockedEntries.Add("0.0.0.0 $domain")
        }
    }

    Write-Host "Writing to the Windows System Hosts file..." -ForegroundColor Cyan
    try {
        # Write everything in a single, bulk operation
        Add-Content -Path $hostsFilePath -Value $blockedEntries
        
        Write-Host "Success! $($domains.Count) domains injected into the hosts file." -ForegroundColor Green
        
        # Flush the DNS Cache so the blocks take effect instantly without rebooting
        Write-Host "Flushing Windows DNS Cache..." -ForegroundColor Cyan
        Clear-DnsClientCache
        ipconfig /flushdns | Out-Null
        
        Write-Host "Your custom, high-speed blocker is now fully active." -ForegroundColor Green
    } catch {
        Write-Host "Error: Could not write to the hosts file. Ensure PowerShell is running as Administrator." -ForegroundColor Red
    }
}
```
4. شايف أول سطر `$domainListPath = "C:\path\to\optimized_adult_list.txt"` في الكود اللي فوق دا
5. شيل C:\path\to\optimized_adult_list.txt من أول سطر وحط مكانه ال path الفعلي للملف النصي اللي أنت نزلته
	1. عشان تعرف ال path الفعلي بتاعه، شوف أنت نزلت الملف دا فين
	2. دوس عليه `Left Click` مرة واحدة بس
	3. وبعدين دوس `Ctrl + Shift + C` مع بعض
	4. كدا أنت عمل نسخ أو copy لل path الفعلي بتاع الملف اللي انت نزلته
	5. روح بقا حط ال path دا مكان C:\path\to\optimized_adult_list.txt
	6. تنويه مهم جدا جدا: أوعى تشيل علامات التنصيص `" "`، أنت بس محتاج تشيل ما بين علامات التنصيص وهي C:\path\to\optimized_adult_list.txt وتحط مكانها ال path الفعلي إللي أنت عملتله copy
