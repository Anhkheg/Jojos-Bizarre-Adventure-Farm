@echo off
rem Runs Studio's MCP server from its own folder, so the link does not depend on this game's path.
cd /d "%LOCALAPPDATA%\Roblox"
if not exist "mcp.bat" exit /b 1
call mcp.bat %*
