<#
.SYNOPSIS
    Event-driven Windows File Explorer window title renamer.
.DESCRIPTION
    Monitors File Explorer windows via Windows UI Automation events and updates
    their window titles to "Sub-folder (Parent)" (e.g., "Projects (Code)").
    Supports both full-path aliases and individual folder-name aliases.
#>

# ==============================================================================
# CONFIGURATION: CUSTOM ALIASES
# ==============================================================================

# 1. Full-Path Aliases (Checked FIRST - matches exact directory paths)
#    Use this when two different projects share the same folder name (e.g., "src" or "Alpha").
#    Key   = Full path (trailing slashes are ignored automatically)
#    Value = Exact window title to display (overrides Sub-folder (Parent) formatting)
$FullPathAliases = @{
    "C:\Work\Alpha\src"    = "src (Alpha)"
    "C:\Work\Beta\src"     = "src (Beta)"
    "C:\Users\Public\Docs" = "Public Docs"
}

# 2. Folder-Name Aliases (Checked SECOND - matches any folder with that leaf name)
#    Applied independently to both the Sub-folder and Parent folder names.
#    Key   = Exact folder name (case-insensitive)
#    Value = Shortened display label
$FolderAliases = @{
    "Documents"                = "Docs"
    "Downloads"                = "DLs"
    "OneDrive - Personal"      = "OneDrive"
    "Client_Deliverables_2026" = "Clients"
}

# ==============================================================================
# WIN32 & UI AUTOMATION SETUP
# ==============================================================================

Add-Type -AssemblyName UIAutomationClient
Add-Type -AssemblyName UIAutomationTypes

Add-Type @"
using System;
using System.Text;
using System.Runtime.InteropServices;

public class Win32Explorer {
    [DllImport("user32.dll", CharSet = CharSet.Auto, SetLastError = true)]
    public static extern bool SetWindowText(IntPtr hWnd, string lpString);

    [DllImport("user32.dll", CharSet = CharSet.Auto, SetLastError = true)]
    public static extern int GetWindowText(IntPtr hWnd, StringBuilder lpString, int nMaxCount);

    [DllImport("user32.dll", CharSet = CharSet.Auto, SetLastError = true)]
    public static extern int GetClassName(IntPtr hWnd, StringBuilder lpClassName, int nMaxCount);
}
"@

# Normalize full-path alias keys (trim trailing slashes) for reliable case-insensitive lookup
$NormalizedFullPathAliases = @{}
foreach ($key in $FullPathAliases.Keys) {
    $cleanKey = $key.TrimEnd('\', '/')
    $NormalizedFullPathAliases[$cleanKey] = $FullPathAliases[$key]
}

$shell = New-Object -ComObject Shell.Application

function Get-FormattedExplorerTitle {
    param (
        [string]$RawPath
    )

    $cleanPath = $RawPath.TrimEnd('\', '/')

    # 1. Check Full-Path Aliases first
    if ($NormalizedFullPathAliases.ContainsKey($cleanPath)) {
        return $NormalizedFullPathAliases[$cleanPath]
    }

    # 2. Fall back to Sub-folder (Parent) + Folder-Name Aliases
    $leaf = Split-Path -Path $RawPath -Leaf
    $parentPath = Split-Path -Path $RawPath -Parent

    if (-not $parentPath) {
        # Root drive fallback (e.g., "C:\")
        if ($FolderAliases.ContainsKey($RawPath)) {
            return $FolderAliases[$RawPath]
        }
        return $RawPath
    }

    $parentLeaf = Split-Path -Path $parentPath -Leaf
    if ($parentLeaf -match '^[A-Za-z]:\\?$') {
        $parentLeaf = $parentLeaf.TrimEnd('\')
    }

    # Apply folder-name aliases if matched
    if ($FolderAliases.ContainsKey($leaf)) {
        $leaf = $FolderAliases[$leaf]
    }
    if ($parentLeaf -and $FolderAliases.ContainsKey($parentLeaf)) {
        $parentLeaf = $FolderAliases[$parentLeaf]
    }

    return "$leaf ($parentLeaf)"
}

function Update-ExplorerTitles {
    try {
        $windows = @($shell.Windows() | Where-Object { $_.Name -eq "File Explorer" })

        foreach ($win in $windows) {
            $hwnd = [IntPtr]$win.HWND
            if ($hwnd -eq [IntPtr]::Zero) { continue }

            $path = $win.Document.Folder.Self.Path

            if ($path -and (Test-Path -LiteralPath $path -ErrorAction SilentlyContinue)) {
                $desiredTitle = Get-FormattedExplorerTitle -RawPath $path

                # Verify existing title to prevent redundant SetWindowText calls / event loops
                $sb = New-Object System.Text.StringBuilder 512
                [Win32Explorer]::GetWindowText($hwnd, $sb, $sb.Capacity) | Out-Null

                if ($sb.ToString() -ne $desiredTitle) {
                    [Win32Explorer]::SetWindowText($hwnd, $desiredTitle) | Out-Null
                }
            }
        }
    }
    catch {
        # Ignore transient COM errors during window creation, tab switching, or closure
    }
}

# Rename any already-open Explorer windows immediately at startup
Update-ExplorerTitles

# ==============================================================================
# UI AUTOMATION EVENT HANDLERS
# ==============================================================================

$automationHandler = [System.Windows.Automation.AutomationEventHandler]{
    param($sender, $eventArgs)
    try {
        $element = [System.Windows.Automation.AutomationElement]$sender
        $hwnd = [IntPtr]$element.Current.NativeWindowHandle

        if ($hwnd -ne [IntPtr]::Zero) {
            $classSb = New-Object System.Text.StringBuilder 256
            [Win32Explorer]::GetClassName($hwnd, $classSb, $classSb.Capacity) | Out-Null

            if ($classSb.ToString() -eq "CabinetWClass") {
                Start-Sleep -Milliseconds 100
                Update-ExplorerTitles
            }
        }
    }
    catch { }
}

$propertyHandler = [System.Windows.Automation.AutomationPropertyChangedEventHandler]{
    param($sender, $eventArgs)
    try {
        $element = [System.Windows.Automation.AutomationElement]$sender
        $hwnd = [IntPtr]$element.Current.NativeWindowHandle

        if ($hwnd -ne [IntPtr]::Zero) {
            $classSb = New-Object System.Text.StringBuilder 256
            [Win32Explorer]::GetClassName($hwnd, $classSb, $classSb.Capacity) | Out-Null

            if ($classSb.ToString() -eq "CabinetWClass") {
                Start-Sleep -Milliseconds 100
                Update-ExplorerTitles
            }
        }
    }
    catch { }
}

$rootElement = [System.Windows.Automation.AutomationElement]::RootElement

[System.Windows.Automation.Automation]::AddAutomationEventHandler(
    [System.Windows.Automation.WindowPattern]::WindowOpenedEvent,
    $rootElement,
    [System.Windows.Automation.TreeScope]::Children,
    $automationHandler
)

[System.Windows.Automation.Automation]::AddAutomationPropertyChangedEventHandler(
    $rootElement,
    [System.Windows.Automation.TreeScope]::Children,
    $propertyHandler,
    [System.Windows.Automation.AutomationElement]::NameProperty
)

# Idle at ~0% CPU until OS events fire
try {
    while ($true) {
        Start-Sleep -Seconds 60
    }
}
finally {
    [System.Windows.Automation.Automation]::RemoveAllEventHandlers()
}
