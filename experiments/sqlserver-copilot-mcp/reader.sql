:ON ERROR EXIT
-- The login the MCP server uses. Run after lab.sql. sqlcmd fills $(READER_PASSWORD) from an environment
-- variable of that name (or pass -v READER_PASSWORD="...").
-- It can read dbo.OvernightWarmRooms and nothing else.
USE master;
GO
CREATE LOGIN coldchain_reader WITH PASSWORD = N'$(READER_PASSWORD)', CHECK_POLICY = ON;
GO
USE ColdChainAiLab;
GO
CREATE USER coldchain_reader FOR LOGIN coldchain_reader;
ALTER ROLE WarmRoomsReader ADD MEMBER coldchain_reader;
GO
