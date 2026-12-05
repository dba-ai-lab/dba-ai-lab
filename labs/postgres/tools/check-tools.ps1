# Which of the lab's tools are installed, and which version? (winget = Windows Package Manager)
$env:WSL_UTF8 = 1
foreach ($id in 'Docker.DockerDesktop', 'Microsoft.VisualStudioCode', 'Git.Git', 'Python.Python.3.12') {
    $row = winget list --id $id -e --disable-interactivity --accept-source-agreements 2>$null |
           Select-String -SimpleMatch $id | Select-Object -First 1
    if ($row) { $v = [regex]::Match($row.Line.Substring($row.Line.IndexOf($id) + $id.Length), '\d+(\.\d+)+').Value
                "{0,-28} installed  {1}" -f $id, $v }
    else      { "{0,-28} MISSING -> winget install -e --id {0}" -f $id }
}
"wsl                          " + ((wsl --version | Select-Object -First 1) -replace '\0', '')
"docker                       " + (docker --version)
"code                         " + (code --version | Select-Object -First 1)
