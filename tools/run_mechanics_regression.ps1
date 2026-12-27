param(
 [string]$Executable = 'D:\DriveLab\tools\Godot\Godot_v4.8-stable_win64_console.exe',
 [switch]$Exported,
 [switch]$IncludeMechanics,
 [string]$Out = 'tests\mechanics\regression'
)
$ErrorActionPreference='Stop'
$root=Split-Path -Parent $PSScriptRoot
Set-Location -LiteralPath $root
$tests=@('hires-test','geometry-test','audio-test','gi-test','pbr-test','bite-test','hill-test','clutch-test','drivetrain-test','performance-test','keyboard-test','wheel-test','accessory-test','visual-regression-test','pad-assessment-test','city-test','exam-progression-test','city-transfer-test','skid-test','throttle-test')
if($IncludeMechanics){$tests+=@('mechanics-test')}
if(-not (Test-Path -LiteralPath $Executable -PathType Leaf)){throw "Executable not found: $Executable"}
New-Item -ItemType Directory -Force -Path $Out | Out-Null
$outPath=(Resolve-Path -LiteralPath $Out).Path
$results=@()
foreach($test in $tests){
 $log=Join-Path $outPath ($test+'.log')
 $args=@('--headless','--log-file',$log)
 if(-not $Exported){$args+=@('--path',$root)}
 $args+=@('--',('--'+$test))
 $capture=& $Executable @args 2>&1
 $exit=$LASTEXITCODE
 $text=$capture | Out-String
 if(Test-Path -LiteralPath $log){$text += Get-Content -LiteralPath $log -Raw}
 $errors=[regex]::Matches($text,'(?im)^(?:SCRIPT ERROR|ERROR):').Count
 $results+= [pscustomobject]@{test=$test;exit_code=$exit;errors=$errors;tail=(($text -split "\r?\n" | Select-Object -Last 10) -join ' | ')}
 $results | ConvertTo-Json -Depth 4 | Set-Content -Encoding UTF8 (Join-Path $outPath 'results.json')
 Write-Host "$test exit=$exit errors=$errors"
}
$failed=@($results|Where-Object {$_.exit_code -ne 0 -or $_.errors -ne 0})
Write-Host "PASSED $($results.Count-$failed.Count)/$($results.Count)"
if($failed.Count){exit 1}else{exit 0}
