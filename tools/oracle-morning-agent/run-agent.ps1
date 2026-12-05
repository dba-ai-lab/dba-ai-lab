# Started by Task Scheduler every morning (or by hand). Runs the agent from the repo venv.
Set-Location $PSScriptRoot
& "$PSScriptRoot\.venv\Scripts\python.exe" "$PSScriptRoot\agent\agent.py"
exit $LASTEXITCODE
