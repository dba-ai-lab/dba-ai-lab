# Build dab-config.json for SQL MCP Server (Data API builder 2.x) against BikeShareLab.
# The connection string is read from %USERPROFILE%\.sqlserver-ai-lab\lab.env (MSSQL_CONNECTION_STRING) at runtime: no secret in the config file.
Set-Location (Split-Path $PSScriptRoot -Parent)
Remove-Item dab-config.json -ErrorAction SilentlyContinue

dab init --database-type mssql --connection-string "@env('MSSQL_CONNECTION_STRING')" --host-mode Development --config dab-config.json

dab add Station     --source dbo.Stations    --permissions "anonymous:read" --description "Bike-share docking stations: name, district, number of docks, opening date."
dab add Bike        --source dbo.Bikes       --permissions "anonymous:read" --description "Bikes in the fleet: model, electric or not, in-service date, status (active, repair, retired)."
dab add Ride        --source dbo.Rides       --permissions "anonymous:read" --description "One row per ride: bike, start and end station, start time, duration in minutes, rider type, fare in EUR."
dab add Maintenance --source dbo.Maintenance --permissions "anonymous:read" --description "Repair tickets per bike. ClosedAt NULL means the ticket is still open."
dab add StationDailyRides --source dbo.vStationDailyRides --source.type view --source.key-fields "StationName,RideDate" --permissions "anonymous:read" --description "Daily ride count and revenue per start station."
dab add IdleBikes   --source dbo.usp_IdleBikes --source.type stored-procedure --parameters.name "Days" --parameters.default "14" --parameters.description "Days without a ride" --permissions "anonymous:execute" --mcp.custom-tool true --description "Bikes with no ride in the last N days (parameter Days)."

dab validate --config dab-config.json


# Lab hardening: MCP only, no REST/GraphQL, no telemetry export
python -c "import json;p='dab-config.json';d=json.load(open(p));d['runtime']['telemetry']={'open-telemetry':{'enabled':False}};d['runtime']['rest']['enabled']=False;d['runtime']['graphql']['enabled']=False;json.dump(d,open(p,'w'),indent=2)"
