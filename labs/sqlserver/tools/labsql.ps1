# Run sqlcmd inside the lab container as sa (password stays inside the container).
#   .\tools\labsql.ps1 -Q "SELECT @@VERSION"
docker exec sqlserver-ai-lab bash /lab-sql/labsql.sh @args
