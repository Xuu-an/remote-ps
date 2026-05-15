#Requires -Version 5.1
<#
.SYNOPSIS
    Resolve a PSCredential for a remote server from Windows Credential Manager.
    Falls back: server-specific -> default -> clone from reference server.
.PARAMETER Server
    Target server hostname.
.PARAMETER CredPrefix
    Credential Manager target prefix. Default: 'IIS-Deploy:'
.PARAMETER ReferenceServer
    Server whose credential to clone when no match is found. Default: 'fshsms135'
.OUTPUTS
    System.Management.Automation.PSCredential or $null
#>
param(
    [Parameter(Mandatory = $true)]
    [string]$Server,

    [string]$CredPrefix = 'IIS-Deploy:',
    [string]$ReferenceServer = 'fshsms135'
)

# Native Windows Credential Manager API via P/Invoke
Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;

public class CredManager {
    [DllImport("advapi32.dll", SetLastError = true, CharSet = CharSet.Unicode)]
    private static extern bool CredReadW(string target, int type, int reservedFlag, out IntPtr credentialPtr);

    [DllImport("advapi32.dll", SetLastError = true)]
    private static extern bool CredFree(IntPtr cred);

    [DllImport("advapi32.dll", SetLastError = true, CharSet = CharSet.Unicode)]
    private static extern bool CredWriteW(ref CREDENTIAL credential, int flags);

    [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
    private struct CREDENTIAL {
        public int Flags;
        public int Type;
        public string TargetName;
        public string Comment;
        public System.Runtime.InteropServices.ComTypes.FILETIME LastWritten;
        public int CredentialBlobSize;
        public IntPtr CredentialBlob;
        public int Persist;
        public int AttributeCount;
        public IntPtr Attributes;
        public string TargetAlias;
        public string UserName;
    }

    public static string[] GetCredential(string target) {
        IntPtr ptr;
        if (CredReadW(target, 1, 0, out ptr)) {
            var cred = (CREDENTIAL)Marshal.PtrToStructure(ptr, typeof(CREDENTIAL));
            string password = cred.CredentialBlobSize > 0
                ? Marshal.PtrToStringUni(cred.CredentialBlob, cred.CredentialBlobSize / 2)
                : "";
            CredFree(ptr);
            return new string[] { cred.UserName, password };
        }
        return null;
    }

    public static bool CopyCredential(string source, string dest) {
        IntPtr ptr;
        if (!CredReadW(source, 1, 0, out ptr)) return false;
        var srcCred = (CREDENTIAL)Marshal.PtrToStructure(ptr, typeof(CREDENTIAL));
        var newCred = new CREDENTIAL();
        newCred.Type = 1;
        newCred.TargetName = dest;
        newCred.UserName = srcCred.UserName;
        newCred.CredentialBlobSize = srcCred.CredentialBlobSize;
        newCred.CredentialBlob = srcCred.CredentialBlob;
        newCred.Persist = 2;
        bool ok = CredWriteW(ref newCred, 0);
        CredFree(ptr);
        return ok;
    }
}
'@ -ErrorAction SilentlyContinue

# --- Resolve credential ---
$result = $null

# 1. Server-specific
$result = [CredManager]::GetCredential("${CredPrefix}${Server}")

# 2. Fallback to default
if (-not $result) {
    $result = [CredManager]::GetCredential("${CredPrefix}default")
}

# 3. Clone from reference server
if (-not $result -and $Server -ne $ReferenceServer) {
    $refTarget = "${CredPrefix}${ReferenceServer}"
    $newTarget = "${CredPrefix}${Server}"
    if ([CredManager]::CopyCredential($refTarget, $newTarget)) {
        Write-Host "[AUTH] Cloned credential from ${ReferenceServer} -> ${Server}" -ForegroundColor DarkYellow
        $result = [CredManager]::GetCredential($newTarget)
    }
}

if ($result) {
    $secPass = New-Object System.Security.SecureString
    foreach ($ch in $result[1].ToCharArray()) { $secPass.AppendChar($ch) }
    $secPass.MakeReadOnly()
    $cred = New-Object System.Management.Automation.PSCredential($result[0], $secPass)
    Write-Host "[AUTH] Using credential: $($result[0])" -ForegroundColor DarkGray
    return $cred
}
else {
    Write-Host "[AUTH] No stored credential found, using current identity." -ForegroundColor DarkGray
    return $null
}
