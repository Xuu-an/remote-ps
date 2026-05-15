---
name: remote-ps
description: Execute PowerShell commands on remote servers via Invoke-Command. Default credential ANDRITZ\fshyon66 from Windows Credential Manager. Use when user says "run on server", "remote execute", "check server", "restart service on", or mentions a server name with a task to perform remotely.
---

# Remote PowerShell

Run arbitrary PowerShell commands on remote servers. Only the server name is required — credentials are resolved automatically from Windows Credential Manager.

## How to use

When the user asks to do something on a remote server, build and execute via:

> **IMPORTANT**: The Bash tool runs in a **bash** shell, not PowerShell. You MUST use the absolute path with forward slashes. `$env:USERPROFILE` is PowerShell syntax and will NOT expand in bash — use `$HOME` or the literal path instead.

```bash
powershell.exe -ExecutionPolicy Bypass -File "$HOME/.claude/skills/remote-ps/scripts/remote-exec.ps1" -Server "<hostname>" -ScriptBlock "<powershell commands>"
```

### Examples

**Check disk space:**
```bash
powershell.exe -ExecutionPolicy Bypass -File "$HOME/.claude/skills/remote-ps/scripts/remote-exec.ps1" -Server "fshsms135" -ScriptBlock "Get-PSDrive -PSProvider FileSystem | Select Name, @{N='GB Free';E={[math]::Round(\$_.Free/1GB,1)}}, @{N='GB Total';E={[math]::Round((\$_.Used+\$_.Free)/1GB,1)}}"
```

**List running services:**
```bash
powershell.exe -ExecutionPolicy Bypass -File "$HOME/.claude/skills/remote-ps/scripts/remote-exec.ps1" -Server "fshsms135" -ScriptBlock "Get-Service | Where-Object Status -eq Running | Select Name, DisplayName"
```

**Restart a Windows service:**
```bash
powershell.exe -ExecutionPolicy Bypass -File "$HOME/.claude/skills/remote-ps/scripts/remote-exec.ps1" -Server "fshsms135" -ScriptBlock "Restart-Service -Name 'W3SVC' -Force"
```

**IIS operations:**
```bash
powershell.exe -ExecutionPolicy Bypass -File "$HOME/.claude/skills/remote-ps/scripts/remote-exec.ps1" -Server "fshsms135" -ScriptBlock "Import-Module WebAdministration; Get-Website | Select Name, State, PhysicalPath"
```

**Run a script file remotely:**
```bash
powershell.exe -ExecutionPolicy Bypass -File "$HOME/.claude/skills/remote-ps/scripts/remote-exec.ps1" -Server "fshsms135" -FilePath "C:/path/to/local-script.ps1"
```

## Credential resolution

1. Looks up `IIS-Deploy:<ServerName>` in Windows Credential Manager
2. Falls back to `IIS-Deploy:default` if server-specific entry not found
3. Falls back to current user identity (domain passthrough) as last resort

Default credential: **ANDRITZ\fshyon66** (stored via iis-deploy skill's setup-credentials.ps1).

## Parameters

| Parameter | Required | Description |
|-----------|----------|-------------|
| `-Server` | Yes | Remote server hostname |
| `-ScriptBlock` | One of these | Inline PowerShell commands to execute |
| `-FilePath` | One of these | Local .ps1 file to execute remotely |
| `-ArgumentList` | No | Arguments to pass to the script block |

## Safety rules

- ALWAYS show the command to the user before executing destructive operations (Stop-Service, Remove-Item, format, delete)
- For read-only queries (Get-*, Select, dir, hostname), execute directly
- If command output is large, pipe through `Select-Object -First 50` or similar
