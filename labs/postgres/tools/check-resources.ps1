# Quick look at what this machine can give the lab.
$os = Get-CimInstance Win32_OperatingSystem
"RAM total : {0:N1} GB   free: {1:N1} GB" -f ($os.TotalVisibleMemorySize/1MB), ($os.FreePhysicalMemory/1MB)
"CPU cores : " + (Get-CimInstance Win32_Processor).NumberOfLogicalProcessors
"Disk C:   : {0:N1} GB free" -f ((Get-PSDrive C).Free/1GB)
docker version --format "Docker    : engine {{.Server.Version}}"
docker info --format "Docker VM : {{.NCPU}} CPUs, {{.MemTotal}} bytes RAM"
