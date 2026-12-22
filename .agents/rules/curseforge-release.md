# CurseForge Release Rules (EagleEye20)

- Releases go to CurseForge through the GitHub webhook, which runs the packager using `.pkgmeta`. Do not remove or bypass this.
- Addon files (EagleEye20.toc, Lua, Textures) live at the REPO ROOT. .pkgmeta uses package-as: EagleEye20 plus an ignore: list for non-addon files; add new non-addon files/folders to that ignore list. Do not reintroduce a nested EagleEye20/ folder or move-folders.
- Single combined build from master: .toc lists all flavors (## Interface: 16001, 20506, 120100 = Forever, TBC Anniversary, Retail). Tags have no flavor suffix: alpha `v0.X.Y-alpha`, beta `v0.X.Y-beta`, release `v0.X.Y`. Add new flavors by appending their Interface number.
- Before tagging, bump `## Version` and `## X-Version` in the `.toc` to match the tag.
- Never delete or re-push an existing tag without user confirmation; use a new version.
- If the game version is missing on CurseForge, try adding `## Interface-BCC: 20506` to the `.toc`.
