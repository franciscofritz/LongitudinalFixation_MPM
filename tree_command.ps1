$drive = "E:\"
$output = @()
$script:processedCount = 0

function Get-TreeStructure {
    param($path, $prefix = "", $isLast = $true)
    
    $script:processedCount++
    if ($script:processedCount % 100 -eq 0) {
        Write-Host "Processing directory $script:processedCount..." -NoNewline
        Write-Host "`r" -NoNewline
    }
    
    $dirName = Split-Path $path -Leaf
    if (-not $dirName) {
        $dirName = $drive.TrimEnd('\')
    }
    
    if ($isLast) {
        $connector = "\-- "
    } else {
        $connector = "+-- "
    }
    $output += $prefix + $connector + $dirName
    
    # Check for files in current directory only (not recursive)
    $files = Get-ChildItem -Path $path -File -ErrorAction SilentlyContinue
    if ($files) {
        $fileTypes = $files | Group-Object Extension | Select-Object Name, Count | Sort-Object Count -Descending
        if ($isLast) {
            $indent = "    "
        } else {
            $indent = "|   "
        }
        $output += $prefix + $indent + "Total Files: $($files.Count)"
        $fileTypes | ForEach-Object {
            $ext = if ($_.Name) { $_.Name } else { "(no extension)" }
            $output += $prefix + $indent + "  $ext : $($_.Count)"
        }
    }
    
    # Get all subdirectories
    $allSubDirs = Get-ChildItem -Path $path -Directory -ErrorAction SilentlyContinue
    
    # For each subdirectory, quickly check if it or any descendant has files
    $subDirsWithFiles = @()
    foreach ($subDir in $allSubDirs) {
        try {
            # Quick check: use -File -Recurse but stop at first file found
            $hasFiles = $false
            $dirFiles = Get-ChildItem -Path $subDir.FullName -File -ErrorAction SilentlyContinue
            if ($dirFiles) {
                $hasFiles = $true
            } else {
                # Check recursively but use a depth limit or timeout
                $recursiveCheck = Get-ChildItem -Path $subDir.FullName -File -Recurse -ErrorAction SilentlyContinue -ErrorVariable err | Select-Object -First 1
                if ($recursiveCheck) {
                    $hasFiles = $true
                }
            }
            if ($hasFiles) {
                $subDirsWithFiles += $subDir
            }
        } catch {
            # Skip directories we can't access
            continue
        }
    }
    
    # Process subdirectories with files
    for ($i = 0; $i -lt $subDirsWithFiles.Count; $i++) {
        $subDir = $subDirsWithFiles[$i]
        $isLastDir = ($i -eq ($subDirsWithFiles.Count - 1))
        if ($isLast) {
            $newPrefix = $prefix + "    "
        } else {
            $newPrefix = $prefix + "|   "
        }
        Get-TreeStructure -path $subDir.FullName -prefix $newPrefix -isLast $isLastDir
    }
}

Write-Host "Starting directory tree scan of $drive..."
$output += $drive.TrimEnd('\')
Get-TreeStructure -path $drive
Write-Host ""
Write-Host "Writing output to file..."
$output | Out-File -FilePath ($drive + "directory_tree.txt") -Encoding UTF8
Write-Host "Directory tree saved to $drive directory_tree.txt"
Write-Host "Total lines in output: $($output.Count)"
Write-Host "Total directories processed: $script:processedCount"
