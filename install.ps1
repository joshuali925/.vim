# disable win+ctrl+shift+alt office key
REG ADD HKCU\Software\Classes\ms-officeapp\Shell\Open\Command /f /t REG_SZ /d rundll32
# use old context menu
REG ADD "HKCU\Software\Classes\CLSID\{86ca1aa0-34aa-4e8b-a509-50c905bae2a2}\InprocServer32" /f /ve
# disable folder type detection
New-Item -Path "HKCU:\Software\Classes\Local Settings\Software\Microsoft\Windows\Shell\Bags\AllFolders\Shell" -Force | Out-Null
Set-ItemProperty "HKCU:\Software\Classes\Local Settings\Software\Microsoft\Windows\Shell\Bags\AllFolders\Shell" -Name FolderType -Value NotSpecified -Type String -Force
# disable bing search
Set-ItemProperty HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Search -Name BingSearchEnabled -Value 0 -Type DWord -Force
# disable background services
Set-ItemProperty -Path "HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Memory Management\PrefetchParameters" -Name EnablePrefetcher -Value 0 -Type DWord -Force
Get-Service DiagTrack, SysMain, WSearch, WSAIFabricSvc, whesvc -ErrorAction SilentlyContinue | Set-Service -StartupType Disabled -PassThru | Stop-Service -Force
# ctr-d exit powershell
New-Item -ItemType Directory -Path ([System.IO.Path]::GetDirectoryName($Profile)) -Force
Add-Content -Path $Profile -Value "Set-PSReadLineKeyHandler -Key 'Ctrl+d' -Function DeleteCharOrExit"

Set-ExecutionPolicy RemoteSigned -Scope CurrentUser
if (([Security.Principal.WindowsPrincipal] [Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    iex "& {$(irm get.scoop.sh)} -RunAsAdmin"
} else {
    irm get.scoop.sh | iex
}
if (Test-Path "Z:\TEMP" -PathType Container) {
    scoop config cache_path "Z:\TEMP\scoop"
    Add-Content -Path "$env:USERPROFILE\.npmrc" -Value "cache=Z:\TEMP\npm"
    [Environment]::SetEnvironmentVariable("UV_CACHE_DIR", "Z:\TEMP\uv", "User")  # will be overwritten by scoop install uv
}
scoop install https://raw.githubusercontent.com/caomengxuan666/Extras/refs/heads/niubash-manifest/bucket/niubash.json  # TODO https://github.com/ScoopInstaller/Extras/pull/19334
$winuxBin = "$env:USERPROFILE\scoop\apps\niubash\current\winuxcmd\usr\bin"  # alternative: scoop install uutils-coreutils
$env:Path = (("$winuxBin;" + $env:Path -split ";" | Select-Object -Unique) -join ";")
scoop bucket add extras  # buckets rely on git, git is provided by niubash
scoop bucket add nerd-fonts
scoop install yazi fzf bat extras/lazygit delta mise nerd-fonts/Maple-Mono-NF-CN
Add-Content -Path "$env:USERPROFILE\.npmrc" -Value "prefix=$env:USERPROFILE\.local\lib\node-packages"

# install gow and setup deduped path
git clone --depth=1 https://github.com/joshuali925/gow -b main "$env:USERPROFILE\scoop\others\gow"
$env:Path >> "$env:USERPROFILE\scoop\others\PATH.bak"
[Environment]::SetEnvironmentVariable("Path", (("$winuxBin;" + [Environment]::GetEnvironmentVariable("Path", "User") + ";$env:USERPROFILE\.local\bin;$env:USERPROFILE\.local\lib\node-packages;$env:LOCALAPPDATA\mise\shims;$env:LOCALAPPDATA\nvim-data\mason\bin;$env:USERPROFILE\scoop\others\gow\bin" -split ";" | Select-Object -Unique) -join ";"), "User")

# add dot files
git clone --filter=blob:none https://github.com/joshuali925/.vim "$env:USERPROFILE\.vim"
[Environment]::SetEnvironmentVariable("RIPGREP_CONFIG_PATH", "$env:USERPROFILE\.vim\config\.ripgreprc", "User")
[Environment]::SetEnvironmentVariable("YAZI_FILE_ONE", "$env:USERPROFILE\scoop\others\gow\usr\bin\file.exe", "User")
New-Item -ItemType Junction -Path "$env:USERPROFILE\vimfiles" -Target "$env:USERPROFILE\.vim"
New-Item -ItemType HardLink -Path "$env:USERPROFILE\.gitconfig" -Target "$env:USERPROFILE\.vim\config\.gitconfig"
New-Item -ItemType Junction -Path "$env:APPDATA\yazi\config" -Target "$env:USERPROFILE\.vim\config\yazi"
New-Item -ItemType Directory -Path "$env:LOCALAPPDATA\lazygit"
New-Item -ItemType HardLink -Path "$env:LOCALAPPDATA\lazygit\config.yml" -Target "$env:USERPROFILE\.vim\config\lazygit_config.yml"
Copy-Item "$env:USERPROFILE\.vim\config\windows-terminal.json" "$env:LOCALAPPDATA\Packages\Microsoft.WindowsTerminal_8wekyb3d8bbwe\LocalState\settings.json"
Add-Content -Path "$env:USERPROFILE\.niubashrc" -Value "source ~/.vim/config/.bashrc`n" -NoNewline

# install neovim
scoop install neovim extras/neovide gcc make
[Environment]::SetEnvironmentVariable("CC", "gcc", "User")  # for treesitter
reg import "$env:USERPROFILE\scoop\apps\neovide\current\install-context.reg"
Remove-Item "$env:USERPROFILE\.vim\config\nvim\autoload" -Force -Recurse
New-Item -ItemType Junction -Path "$env:USERPROFILE\.vim\config\nvim\autoload" -Target "$env:USERPROFILE\.vim\autoload"
git -C "$env:USERPROFILE\.vim" update-index --skip-worktree config/nvim/autoload
Add-Content -Path "$env:USERPROFILE\.vim\.git\info\exclude" -Value "/config/nvim/autoload"
Remove-Item "$env:LOCALAPPDATA\nvim" -Force -Recurse -ErrorAction SilentlyContinue
New-Item -ItemType Junction -Path "$env:LOCALAPPDATA\nvim" -Target "$env:USERPROFILE\.vim\config\nvim"
nvim --headless +quitall
