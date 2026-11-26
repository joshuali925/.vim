# Dot Files ![](https://img.shields.io/github/repo-size/joshuali925/.vim?style=for-the-badge&label=SIZE&logo=codesandbox&color=8BD5CA&labelColor=302D41&logoColor=D9E0EE)

### Install tools and configs

```bash
time bash -c "$(curl -fsSL https://raw.githubusercontent.com/joshuali925/.vim/HEAD/install.sh)" && SHELL=$(which zsh) exec zsh
```

### Run bash with configs

```bash
bash -c "$(curl -fsSL https://raw.githubusercontent.com/joshuali925/.vim/HEAD/local-bin/bashrc)"
```

Without downloading external binaries

```bash
bash -c "$(curl -fsSL https://raw.githubusercontent.com/joshuali925/.vim/HEAD/local-bin/bashrc)" -- --no-binary-downloads
```

<details>
<summary>Without downloading anything</summary>

Copy base64 on local machine, from local ~/.vim if run in `~` or `~/.vim`, otherwise from github

```bash
case $PWD in ~|~/.vim) src=~/.vim ;; *) src=.vim-master && curl -fsSL https://github.com/joshuali925/.vim/archive/master.tar.gz | tar xz ;; esac
echo "mkdir -p ~/.vim; base64 -d <<<$(cd "$src" && { [ "$src" = ~/.vim ] && git ls-files || find . ! -type d; } | tar cJf - --exclude={bin,config/surfingkeys.js,config/hammerspoon,config/nvim,config/zsh,config/claude,config/wezterm,config/snippets,config/herdr} -T - | base64 | tr -d '\r\n') | tar xvJ -C \"\$HOME/.vim\" && ~/.vim/local-bin/bashrc --no-binary-downloads" | pbcopy
[ "$src" = ~/.vim ] || rm -rf "$src"
```

paste and run in target machine. To transfer through ssh, change `pbcopy` to `ssh <host> bash`.

</details>

### Run alpine docker environment

```bash
docker run -e TERM --network host -w /root -it --rm alpine:edge sh -uelic '
  apk add curl bash vim
  bash -c "$(curl -fsSL https://raw.githubusercontent.com/joshuali925/.vim/HEAD/local-bin/bashrc)"'
```

### Windows (PowerShell)

```powershell
irm https://raw.githubusercontent.com/joshuali925/.vim/HEAD/install.ps1 | iex
```

### Mac OS

- Configs

```
Keyboard -> Shortcuts -> Services -> Searching -> Look Up in Dictionary: command-option-t
                      -> Input Sources: only keep "Select next source" as option-space
                      -> Mission Control: change "Move left a space" and "Move right a space" to control-option-command-left and control-option-command-right
                      -> Keyboard: Move focus to next window: command-option-tab

Trackpad -> Point & Click -> Set "Tracking speed" to 8, "Click" to "Light", enable "Tap to click"
         -> More Gestures -> Set "Swipe between full-screen applications", "Mission Control" to Off

Spotlight -> Uncheck all except Calculator, Calendar, Dictionary, System Settings, Apps, Menu Items

Maccy -> Preferences -> Hotkey -> control-shift-v
                     -> Paste automatically (command-shift-enter pastes without formatting)
                     -> History size 999

DarkModeBuddy -> Go Dark When Ambient Light Falls Below: 3
              -> Delay Time: 30s

Handy -> General -> Transcribe -> change to right cmd

Keyboard specific rules: ln -s ~/.vim/config/hammerspoon ~/.hammerspoon; ln -s ~/.vim/config/hammerspoon/karabiner.json ~/.config/karabiner/assets/complex_modifications/
Karabiner-Elements -> Complex Modifications -> Add predefined rule -> Enable All
```

- Surfingkeys settings: https://raw.githubusercontent.com/joshuali925/.vim/HEAD/config/surfingkeys.js
