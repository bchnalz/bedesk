# If Microsoft Defender blocks the server files

Defender often labels remote-access tools (AnyDesk, RustDesk and others) as
"potentially unwanted" even when they come from the official release. Only
allow it if the files came from github.com/rustdesk/rustdesk-server.

1. Open Windows Security > Virus & threat protection > Protection history.
   Check that the blocked item is a file under `C:\Program Files\BeDesk Server`
   (or the RustDesk server zip) and note the detection name.
2. Windows Security > Virus & threat protection > Manage settings >
   Exclusions > Add or remove exclusions > Add an exclusion > Folder, and
   choose `C:\Program Files\BeDesk Server` (create the folder first if needed).
3. Run `setup-server.ps1` again as Administrator.
