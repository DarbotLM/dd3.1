#Requires -Version 5.1
[CmdletBinding()]
param(
    [ValidateSet('Help', 'Install', 'Check', 'Launch')]
    [string]$Action = 'Help',
    [switch]$NoBrowser,
    [string]$NodeExe
)

$ErrorActionPreference = 'Stop'

function Invoke-Checked([string]$Program, [string[]]$Arguments) {
    & $Program @Arguments
    if ($LASTEXITCODE -ne 0) {
        throw "$Program exited with code $LASTEXITCODE."
    }
}

$runtimeDirectory = Join-Path $env:LOCALAPPDATA 'DarbotTools/dd3.1-node20'
$bundledNode = Join-Path $runtimeDirectory 'node_modules/node-win-x64/bin/node.exe'
if (-not $NodeExe) { $NodeExe = $bundledNode }

Push-Location (Split-Path $PSScriptRoot -Parent)
try {

    switch ($Action) {
        Help {
            Write-Output 'D3 toolbox. Install restores the Yarn lockfile and sets up the legacy Node runtime. Check runs the tests and linter. Launch builds the UMD bundle and opens a local D3 force-graph example.'
        }
        Install {
            if ($NodeExe -eq $bundledNode -and -not (Test-Path -LiteralPath $bundledNode)) {
                Invoke-Checked npm @('install', '--prefix', $runtimeDirectory, '--ignore-scripts', '--no-audit', '--no-fund', '--save-exact', 'node-win-x64@20.20.2')
            }
            Invoke-Checked yarn @('install', '--frozen-lockfile')
        }
        Check {
            $testFiles = @(Get-ChildItem test -Recurse -Filter '*-test.js' | Select-Object -ExpandProperty FullName)
            Invoke-Checked $NodeExe (@('node_modules/mocha/bin/mocha.js', '--timeout', '15000') + $testFiles)
            Invoke-Checked $NodeExe @('node_modules/eslint/bin/eslint.js', 'src', 'test')
        }
        Launch {
            Invoke-Checked $NodeExe @('node_modules/rollup/dist/bin/rollup', '-c')
            $demoPath = 'dist/toolbox-force-graph.html'
            @"
<!doctype html>
<html lang="en">
<head><meta charset="utf-8"><title>D3 force graph example</title></head>
<body>
<svg width="600" height="400" role="img" aria-label="D3 force graph with three nodes"></svg>
<script src="d3.js"></script>
<script>
const nodes = [{ id: "A" }, { id: "B" }, { id: "C" }];
const links = [{ source: "A", target: "B" }, { source: "B", target: "C" }];
const simulation = d3.forceSimulation(nodes)
  .force("link", d3.forceLink(links).id(node => node.id).distance(100))
  .force("charge", d3.forceManyBody())
  .force("center", d3.forceCenter(300, 200))
  .stop();
simulation.tick(200);
const svg = d3.select("svg");
svg.selectAll("line").data(links).join("line")
  .attr("x1", link => link.source.x).attr("y1", link => link.source.y)
  .attr("x2", link => link.target.x).attr("y2", link => link.target.y)
  .attr("stroke", "#526579");
svg.selectAll("circle").data(nodes).join("circle")
  .attr("cx", node => node.x).attr("cy", node => node.y)
  .attr("r", 12).attr("fill", "#0f766e")
  .append("title").text(node => node.id);
</script>
</body>
</html>
"@ | Set-Content -LiteralPath $demoPath -Encoding UTF8
            $artifact = (Resolve-Path -LiteralPath $demoPath).Path
            Write-Output $artifact
            if (-not $NoBrowser) { Start-Process $artifact }
        }
    }

} finally {
    Pop-Location
}
