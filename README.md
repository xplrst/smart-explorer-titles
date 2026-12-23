# Explorer Parent Renamer

An event-driven Windows background utility that automatically renames open File Explorer windows to **`Sub-folder (Parent)`** (e.g., `Projects (Code)` instead of `Projects`), making minimized taskbar previews, taskbar labels, and `Alt + Tab` switchers immediately distinguishable.

---

## Included Files

* **`ExplorerParentRenamer.ps1`** — Main event-driven PowerShell watcher using Windows UI Automation (`0%` idle CPU) with support for full-path and folder-name aliases.
* **`InstallScheduledTask.ps1`** — One-click installer script that registers `ExplorerParentRenamer` in Windows Task Scheduler and starts it immediately.
* **`README.md`** — Setup, alias configuration, and management instructions.

---

## Quick Setup (Scheduled Task)

1. **Extract the bundle** to a permanent folder on your PC, such as:
   ```text
   C:\Scripts\ExplorerParentRenamer\
   ```
   *(Note: Keep all files in their permanent location before running the installer, as Task Scheduler points directly to that folder path.)*

2. **Clean up any older startup versions** (if upgrading from a previous version):
   * Open `Win + R` -> `shell:startup` and remove any `StartExplorerRenamer.vbs` shortcut.
   * Open **Task Manager** and end any existing background `powershell.exe` instance running the old script.

3. **Run the Scheduled Task installer:**
   * Right-click **`InstallScheduledTask.ps1`** and select **Run with PowerShell**, **or** run it from a PowerShell terminal:
     ```powershell
     cd C:\Scripts\ExplorerParentRenamer
     powershell -ExecutionPolicy Bypass -File .\InstallScheduledTask.ps1
     ```

4. **Verify:** Open or switch tabs in any File Explorer window—the taskbar hover title and `Alt + Tab` label will immediately update to `Sub-folder (Parent)`.

---

## Configuring Custom Aliases

Open **`ExplorerParentRenamer.ps1`** in any text editor to customize the two alias tables at the top of the file.

### 1. Full-Path Aliases (`$FullPathAliases`) — Checked First
Use `$FullPathAliases` when you have multiple directories with identical names (e.g., multiple `src` or `docs` folders across different repositories) and want complete control over the exact window title:

```powershell
$FullPathAliases = @{
    "C:\Work\Alpha\src"    = "src (Alpha)"
    "C:\Work\Beta\src"     = "src (Beta)"
    "C:\Users\Public\Docs" = "Public Docs"
}
```
* **Priority:** Checked before `$FolderAliases`.
* **Behavior:** Replaces the entire window title with your exact value. Trailing backslashes (`\`) are normalized automatically.

### 2. Folder-Name Aliases (`$FolderAliases`) — Checked Second
Use `$FolderAliases` to shorten long or verbose directory names wherever they appear (as either the active sub-folder or the parent folder):

```powershell
$FolderAliases = @{
    "Documents"                = "Docs"
    "Downloads"                = "DLs"
    "OneDrive - Personal"      = "OneDrive"
    "Client_Deliverables_2026" = "Clients"
}
```
* **Example:** `C:\Users\Name\Documents\Projects` becomes **`Projects (Docs)`**.
* **Example:** `D:\Client_Deliverables_2026\Invoices` becomes **`Invoices (Clients)`**.

### Applying Alias Changes
After editing and saving `ExplorerParentRenamer.ps1`, restart the Scheduled Task in PowerShell to load your new rules:

```powershell
Stop-ScheduledTask -TaskName "ExplorerParentRenamer"; Start-ScheduledTask -TaskName "ExplorerParentRenamer"
```

---

## Recommended Windows Taskbar Setting

To make renamed titles visible directly on the taskbar without hovering:
1. Open **Settings > Personalization > Taskbar > Taskbar behaviors**.
2. Set **Combine taskbar buttons and hide labels** to **Never** or **When taskbar is full**.

---

## Managing & Uninstalling

You can manage the background watcher anytime via **Task Scheduler** (`taskschd.msc`) or PowerShell:

* **Check status:**
  ```powershell
  Get-ScheduledTask -TaskName "ExplorerParentRenamer" | Get-ScheduledTaskInfo
  ```
* **Stop temporarily:**
  ```powershell
  Stop-ScheduledTask -TaskName "ExplorerParentRenamer"
  ```
* **Start manually:**
  ```powershell
  Start-ScheduledTask -TaskName "ExplorerParentRenamer"
  ```
* **Uninstall completely:**
  ```powershell
  Stop-ScheduledTask -TaskName "ExplorerParentRenamer" -ErrorAction SilentlyContinue
  Unregister-ScheduledTask -TaskName "ExplorerParentRenamer" -Confirm:$false
  ```
