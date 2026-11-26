#!/usr/bin/env bash
# shellcheck disable=2155

NODE_VERSION=22.23.4
YARN_VERSION=1.22.10
JDK_VERSION=25
BACKUP_DIR=$HOME/config-backup

BG_RED=$'\033[41m'
CYAN=$'\033[0;36m'
YELLOW=$'\033[0;33m'
BLACK=$'\033[1;30m'
NC=$'\033[0m'

usage() {
  echo "usage: bash $0 [install <package> ...]" >&2
  compgen -A function | awk '/^install-/ { sub(/^install-/, ""); if (length(output) == 0) output = $0; else output = output ", " $0 } END { print "  packages list: " output }' >&2
  exit 1
}

init() {
  [[ -n $INSTALL_ENV_INIT ]] && return 0 || INSTALL_ENV_INIT=1
  set -euo pipefail
  cd
  export PATH="$HOME/.local/bin:$PATH:$HOME/.vim/bin"
  detect-env
}

install() {
  [[ $# -eq 0 ]] && usage
  init
  for package in "$@"; do
    if declare -F "install-$package" > /dev/null; then
      "install-$package"
    elif declare -F "install-${package%-*}" > /dev/null; then
      "install-${package%-*}" "${package##*-}"  # `$0 install swap-8` would install swap of 8G
    else
      log "Unknown package \"$package\", skipping.."
    fi
  done
}

detect-env() {
  case $(uname -m) in
    # mac shows i386 for x86_64
    i[36]86 | amd64 | x86_64)
      ARCHITECTURE=x86_64 ;;
    *aarch64* | *armv8* | arm64)
      ARCHITECTURE=arm64 ;;
    *)
      echo 'architecture not supported, exiting..' >&2
      exit 1 ;;
  esac
  case $(uname | tr '[:upper:]' '[:lower:]') in
    linux*)
      PLATFORM=linux
      if [[ -x $(command -v yum) ]]; then
        PACKAGE_MANAGER=yum
      elif [[ -x $(command -v apt-get) ]]; then
        PACKAGE_MANAGER=apt-get
      elif [[ -x $(command -v apk) ]]; then
        PACKAGE_MANAGER=apk
      else
        echo 'package manager not supported' >&2
      fi ;;
    darwin*)
      PLATFORM=darwin PACKAGE_MANAGER=brew ;;
    *)
      echo 'os not supported, exiting..' >&2
      exit 1 ;;
  esac
}

sudo() {
  [[ $EUID -ne 0 ]] && set -- command sudo "$@"
  "$@"
}

log() {
  echo -e "${CYAN}${*}${NC}" >&2
}

append-once() {
  for file in "${@:2}"; do grep -qxF "$1" "$file" 2> /dev/null || echo "$1" >> "$file"; done
}

backup() {
  for arg in "$@"; do
    if [[ -e $arg ]] || [[ -L $arg ]]; then  # -L is needed for broken symlinks
      mkdir -p "$BACKUP_DIR"
      mv -v "$arg" "$BACKUP_DIR/$(basename "$arg").backup_$(tr -cd 'a-f0-9' < /dev/urandom | head -c 8)"  # .backup_$(date +%s) suffix won't be unique in this script
    fi
  done
}

link-file() {
  local sourceFile="$1" destFile="$2"
  mkdir -p "${destFile%/*}"
  backup "$destFile"
  ln -s "${@:3}" "$sourceFile" "$destFile" || ln -s "$sourceFile" "$destFile"
  log "Linked $sourceFile to $destFile"
}

install-devtools() {
  log '\nInstalling development tools..'
  if [[ $OSTYPE = linux-android ]]; then
    pkg upgrade -y -o DPkg::Options::='--force-confnew' && apt update && apt upgrade -y && pkg install -y proot zsh openssh wget git vim termux-exec diffutils fd ripgrep lazygit tmux bat git-delta neovim file  # yazi requires file
    chsh -s zsh "$(whoami)"
    mkdir -p ~/temp && cd ~/temp
    wget https://github.com/ryanoasis/nerd-fonts/releases/latest/download/JetBrainsMono.zip && unzip JetBrainsMono.zip
    mv JetBrainsMonoNLNerdFontMono-Regular.ttf ~/.termux/font.ttf
    git clone https://github.com/adi1090x/termux-style --depth=1 && cd termux-style && ./install && cd ~
    rm -rf ~/temp
  elif [[ $PLATFORM:$PACKAGE_MANAGER = linux:yum ]]; then
    sudo yum groupinstall -y 'Development Tools' && sudo yum install -y zsh git vim
    sudo yum install -y epel-release || true
  elif [[ $PLATFORM:$PACKAGE_MANAGER = linux:apt-get ]]; then
    sudo locale-gen en_US.UTF-8 && sudo update-locale LANG=en_US.UTF-8
    sudo apt-get update && sudo env DEBIAN_FRONTEND=noninteractive apt-get install -y build-essential zsh git curl unzip file gawk  # yazi requires file, tmux-picker requires gawk
  elif [[ $PLATFORM:$PACKAGE_MANAGER = linux:apk ]]; then
    sudo apk add bash zsh git curl alpine-sdk
  elif [[ $PLATFORM = darwin ]]; then
    bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
    export PATH="/opt/homebrew/bin:$PATH"
    brew install -y coreutils wget xz
    append-once "export PATH=\"$(brew --prefix)/bin:$(brew --prefix)/sbin:$(brew --prefix)/opt/coreutils/libexec/gnubin:\$PATH\"" ~/.bashrc ~/.zshrc
    brew install -y grep && link-file "$(which ggrep)" ~/.local/bin/grep
    brew install -y gnu-sed && link-file "$(which gsed)" ~/.local/bin/sed
    brew install -y findutils && link-file "$(which gxargs)" ~/.local/bin/xargs
    brew install -y gawk && link-file "$(which gawk)" ~/.local/bin/awk
    brew install -y gnu-tar && link-file "$(which gtar)" ~/.local/bin/tar
    export PATH="$HOME/.local/bin:$(brew --prefix)/opt/coreutils/libexec/gnubin:$PATH"
    local fpath_line="FPATH=\"$(brew --prefix)/share/zsh/site-functions:\$FPATH\""
    grep -qxF "$fpath_line" ~/.zshrc 2> /dev/null || sed -i -e "1i$fpath_line" ~/.zshrc
    log 'Installed homebrew and packages, exported to ~/.zshrc and ~/.bashrc'
    defaults write -g com.apple.swipescrolldirection -bool false
    defaults write -g InitialKeyRepeat -int 15
    defaults write -g KeyRepeat -int 2
    defaults write -g ApplePressAndHoldEnabled -bool false
    defaults write -g NSAutomaticDashSubstitutionEnabled -bool false
    defaults write -g NSAutomaticPeriodSubstitutionEnabled -bool false
    defaults write -g NSAutomaticQuoteSubstitutionEnabled -bool false
    defaults write -g NSAutomaticCapitalizationEnabled -bool false
    defaults write -g NSAutomaticSpellingCorrectionEnabled -bool false
    defaults write com.apple.dock wvous-br-corner -int 1  # disable Quick Note on Hot Corners
    log 'Updated mac settings'  # https://sxyz.blog/macos-setup/
    # git clone https://github.com/iDvel/rime-ice ~/Library/Rime --depth=1  # open rime from /Library/Input Methods/Squirrel.app
    # sed -i 's/\(Shift_[LR]: \)noop/\1commit_code/' ~/Library/Rime/default.yaml  # https://github.com/iDvel/rime-ice/pull/129
    # brew install -y apfel btop pstree
    # brew install -y --cask font-jetbrains-mono-nerd-font wezterm@nightly neovide linearmouse maccy pixpin thaw@beta doll squirrel-app darkmodebuddy coconutbattery handy orion orbstack cardinal-search windows-app
    # tempfile=$(mktemp) && curl -o $tempfile https://raw.githubusercontent.com/wez/wezterm/main/termwiz/data/wezterm.terminfo && tic -x -o ~/.terminfo $tempfile && rm $tempfile
    # to update casks: brew upgrade --cask --greedy
    # to update one cask: brew upgrade --cask wezterm@nightly --greedy-latest
    # manually install https://recordly.dev/, https://github.com/Jarvis322/MacWake
    # pixpin alternative: https://github.com/duongductrong/Snapzy, https://github.com/flameshot-org/flameshot
  fi
}

install-dotfiles() {
  log 'Cloning dotfiles..'
  if [[ ! -f ~/.vim/config/.bashrc ]]; then
    backup ~/.vim
    git clone --filter=blob:none https://github.com/joshuali925/.vim.git ~/.vim
  fi
  log 'Creating directories..'
  mkdir -pv ~/.local/{bin,lib} ~/.ssh ~/projects
  log 'Linking configurations..'
  append-once 'source ~/.vim/config/.bashrc' ~/.bashrc
  append-once 'source ~/.vim/config/zsh/.zshrc' ~/.zshrc
  append-once 'source ~/.vim/config/env.sh' ~/.zshenv
  append-once 'skip_global_compinit=1' ~/.zshenv
  log "Ensured 'source ~/.vim/config/.bashrc' in ~/.bashrc"
  log "Ensured 'source ~/.vim/config/zsh/.zshrc' in ~/.zshrc"
  log "Ensured 'source ~/.vim/config/env.sh' in ~/.zshenv"
  log "Ensured 'skip_global_compinit=1' in ~/.zshenv"
  append-once 'Include ~/.vim/config/ssh_config' ~/.ssh/config
  append-once 'Include ~/.ssh/ec2hosts' ~/.ssh/config
  link-file ~/.vim/config/nvim ~/.config/nvim --relative
  link-file ~/.vim/config/.tmux.conf ~/.config/tmux/tmux.conf --relative
  link-file ~/.vim/config/.gitconfig ~/.gitconfig --relative
  link-file ~/.vim/config/.ideavimrc ~/.config/ideavim/ideavimrc --relative
  link-file ~/.vim/config/yazi ~/.config/yazi --relative
  link-file ~/.vim/config/lazygit_config.yml ~/.config/lazygit/config.yml --relative
  if [[ $PLATFORM = darwin ]]; then
    link-file ~/.vim/config/lazygit_config.yml ~/Library/Application\ Support/lazygit/config.yml
    link-file ~/.vim/config/wezterm/wezterm.lua ~/.config/wezterm/wezterm.lua
    mkdir -p ~/.config/neovide && echo 'frame = "none"' > ~/.config/neovide/config.toml
  elif [[ $OSTYPE = linux-android ]]; then
    append-once 'export SSH_CLIENT=1 TMUX_NO_TPM=1' ~/.zshrc
    append-once 'export EDITOR=vim' ~/.zshrc
    append-once "bindkey '\\ej' down-line-or-beginning-search" ~/.zshrc
    append-once "bindkey '\\ek' up-line-or-beginning-search" ~/.zshrc
    append-once "bindkey '\\el' forward-char" ~/.zshrc
    append-once "bindkey '\\e;' beginning-of-line" ~/.zshrc
    append-once "bindkey \"\\e'\" end-of-line" ~/.zshrc
    append-once "bindkey '\\eu' undo" ~/.zshrc
  fi
  log 'Installed dotfiles'
}

install-docker() {
  if [[ $PLATFORM != linux ]]; then
    log 'Unsupported platform..'
    return 1
  fi
  local runtime="${1:-docker}"
  log "Installing $runtime.."
  if [[ $runtime = kiri ]]; then
    curl -fsSL https://runkiri.com/install.sh | bash
  elif [[ $PACKAGE_MANAGER = yum ]]; then
    sudo yum install -y docker
  else
    curl -fsSL https://get.docker.com/ | sh
  fi
  log "Adding user to $runtime group.."
  sudo groupadd "$runtime" || true
  sudo usermod -aG "$runtime" "$USER"
  if [[ $runtime = docker ]]; then sudo systemctl restart docker; fi
  sudo chmod 666 "${2:-/var/run/docker.sock}"  # groupadd will take effect after shell re-login and newgrp only changes group for the current shell session. enable read write access for other groups now to work immediately
  docker completion zsh > ~/.vim/config/zsh/completions/_docker
  log "Installed $runtime"
}

install-kiri() {
  install-docker kiri /run/kiri/docker.sock
}

install-user() {
  local name="${1:-}" home path entry
  if [[ -z $name ]]; then echo "usage: bash $0 install user-<name>" >&2; exit 1; fi
  local -a links=("$HOME"/.local/bin/* "$HOME"/{.local/lib/nvim,.local/share/nvim/site,.local/share/nvim/mason,.config/tmux/plugins,.terminfo}) copies=(.local/zim .cache/p10k-term/gitstatus) readable sudo=(command) as
  if [[ $PLATFORM = darwin ]]; then
    home="$HOME/sandbox/$name"
    local prefix=$(brew --prefix) launcher="$HOME/.local/bin/sandbox-$name"
    local brew_path="$prefix/bin:$prefix/sbin:$prefix/opt/coreutils/libexec/gnubin"
    as=(sandbox-exec -p "(version 1) (allow default) (deny file-write*) (allow file-write* (subpath \"$home\") (subpath \"/private/tmp\") (subpath \"/private/var/folders\") (regex #\"^/dev/\")) (deny signal) (allow signal (target same-sandbox))"
      env -i "HOME=$home" "USER=$USER" "LOGNAME=$USER" "SHELL=$(command -v zsh)" "TMPDIR=$home/.vim/tmp" "TMUX_TMPDIR=$home/.vim/tmp" "MISE_CEILING_PATHS=$HOME" "PATH=$brew_path:/usr/bin:/bin:/usr/sbin:/sbin")
    log "Creating sandbox $home.."
    mkdir -p "$home/.vim"
    append-once "export PATH=\"$brew_path:\$PATH\"" "$home/.bashrc" "$home/.zshrc"
    cat > "$launcher" << EOF
#!/usr/bin/env bash
case \${1:-} in
  '') ;;
  -h | --help) echo "Usage: \${0##*/} [--delete]"; exit ;;
  --delete) rm -rf '$home' '$launcher' && echo 'Deleted sandbox $home'; exit ;;
  *) "\$0" --help >&2; exit 2 ;;
esac
cd '$home' || exit 1
exec $(printf '%q ' "${as[@]}") TERM="\${TERM:-xterm-256color}" COLORTERM="\${COLORTERM:-}" TERM_PROGRAM="\${TERM_PROGRAM:-}" LANG="\${LANG:-en_US.UTF-8}" zsh -l
EOF
    chmod +x "$launcher"
  else
    home="${HOME%/*}/$name" sudo=(sudo) as=(sudo -u "$name" -H)
    log "Creating user $name.."
    sudo useradd -m -d "$home" -s "$(command -v zsh)" "$name"
    for entry in "$(id -gn)" docker kiri; do if getent group "$entry" > /dev/null; then sudo usermod -aG "$entry" "$name"; fi; done
    log "Setting up environment.."
    for path in "${links[@]}" ~/.local/share/mise/installs; do if [[ -e $path && ! -L $path ]]; then readable+=("$path"); fi; done
    for entry in "${links[@]}"; do
      if [[ ! -L $entry ]] || ! entry=$(readlink -e "$entry"); then continue; fi
      for path in "${readable[@]}"; do if [[ $entry/ = "$path"/* ]]; then continue 2; fi; done
      if [[ $entry =~ ^"$HOME"(/[^/]+){1,3} ]]; then readable+=("${BASH_REMATCH[0]}"); fi
    done
    for path in "${readable[@]}"; do while [[ $path != "$HOME" ]]; do path=${path%/*}; chmod g+x "$path"; done; done
    chmod -R g+rX "${readable[@]}"
    sudo mkdir -m 700 "$home/.vim" "$home/.ssh"
    if [[ -f ~/.ssh/authorized_keys ]]; then sudo cp ~/.ssh/authorized_keys "$home/.ssh/"; fi
  fi
  (cd ~/.vim && { printf '.git\0'; git ls-files -z | while IFS= read -r -d '' path; do if [[ -e $path || -L $path ]]; then printf '%s\0' "$path"; fi; done; } | "${sudo[@]}" xargs -0 cp -a --reflink=auto --parents -t "$home/.vim")
  (cd ~ && for path in "${copies[@]}"; do if [[ -e $path ]]; then "${sudo[@]}" cp -a --reflink=auto --parents "$path" "$home"; fi; done)
  if [[ $PLATFORM != darwin ]]; then sudo chown -R "$name:$(id -gn "$name")" "$home"; fi
  "${as[@]}" bash "$home/.vim/install.sh" install dotfiles
  for path in "${links[@]}"; do
    if [[ ! -e $path ]]; then continue; fi
    "${as[@]}" mkdir -p "$(dirname "${path/#"$HOME"/$home}")"
    "${as[@]}" ln -sT "$path" "${path/#"$HOME"/$home}"
  done
  if [[ -x ~/.local/bin/mise ]]; then "${as[@]}" "$home/.local/bin/mise" -C "$home" settings set shared_install_dirs "$HOME/.local/share/mise/installs"; fi
  if [[ $PLATFORM = darwin ]]; then
    log "Created sandbox $home, enter with ${YELLOW}sandbox-$name${CYAN}, delete with ${YELLOW}sandbox-$name --delete"
  else
    log "Created user $name, log in with ${YELLOW}ssh $name@localhost${CYAN} or ${YELLOW}sudo su - $name"
    log "Grant sudo with ${YELLOW}sudo usermod -aG $(if getent group sudo > /dev/null; then echo sudo; else echo wheel; fi) $name${CYAN}, delete with ${YELLOW}sudo pkill -u $name; pidwait -u $name; sudo userdel -r $name"
  fi
}

install-java() {  # JDK list: https://raw.githubusercontent.com/shyiko/jabba/HEAD/index.json
  log "Installing java $JDK_VERSION.."
  mise use -g "java@$JDK_VERSION"
  export JAVA_HOME="$(mise where java)"
  append-once "export JAVA_HOME=\"$JAVA_HOME\"" ~/.bashrc ~/.zshrc
  log "Installed $JDK_VERSION, exported JAVA_HOME to ~/.bashrc and ~/.zshrc, restart your shell"
}

install-system-python() {  # environment for install from source: https://github.com/pyenv/pyenv/wiki#suggested-build-environment
  log "Installing python system-wide.."
  if [[ $PLATFORM:$PACKAGE_MANAGER = linux:yum ]]; then
    sudo yum install -y python3-devel
  elif [[ $PLATFORM:$PACKAGE_MANAGER = linux:apt-get ]]; then
    sudo apt-get update && sudo env DEBIAN_FRONTEND=noninteractive apt-get install -y python3-dev python3-venv python3-pip
  elif [[ $PLATFORM:$PACKAGE_MANAGER = linux:apk ]]; then
    sudo apk add python3
  elif [[ $PLATFORM != darwin ]]; then
    log 'Unsupported platform..'
    return 1
  fi
  if ! builtin command -v pip3 > /dev/null 2>&1; then curl https://bootstrap.pypa.io/get-pip.py | python3; fi
  log 'Installed python3, pip3'
}

install-node() {
  log "Installing node $NODE_VERSION.."
  MISE_NODE_VERIFY=false mise use -g "nodejs@$NODE_VERSION"
  mise x -- npm config set prefix ~/.local/lib/node-packages
  log 'Installing node packages..'
  mise x -- npm install -g --cache ~/.local/lib/npm-temp-cache "yarn@$YARN_VERSION" || true
  rm -rf ~/.local/lib/npm-temp-cache
  curl -L https://raw.githubusercontent.com/zsh-users/zsh-completions/HEAD/src/_yarn -o ~/.vim/config/zsh/completions/_yarn
  log 'Installed node, yarn'
}

install-tmux() {
  log 'Installing tmux..'
  backup ~/.local/bin/tmux
  tmux -V
  log 'Installing tmux plugins..'
  if [[ ! -d ~/.config/tmux/plugins/tpm ]]; then
    git clone https://github.com/tmux-plugins/tpm ~/.config/tmux/plugins/tpm --depth=1
  else
    TMUX_PLUGIN_MANAGER_PATH=$HOME/.config/tmux/plugins/ ~/.config/tmux/plugins/tpm/bin/update_plugins all || true
  fi
  TMUX_PLUGIN_MANAGER_PATH=$HOME/.config/tmux/plugins/ ~/.config/tmux/plugins/tpm/bin/install_plugins || true
  if [[ ! -d ~/.terminfo ]]; then
    curl -LO https://invisible-island.net/datafiles/current/terminfo.src.gz && gunzip terminfo.src.gz
    tic -xe tmux-256color terminfo.src && rm terminfo.src
    log 'Installed tmux-256colors terminfo to ~/.terminfo'
  fi
  log 'Installed tmux and plugins'
}

install-neovim() {
  log "Installing neovim.."
  backup ~/.local/lib/nvim ~/.local/bin/nvim
  ~/.vim/bin/nvim --version
  timeout 120 ~/.local/bin/nvim --headless +quitall || true
  if [[ $PLATFORM = darwin ]]; then
    nvim -u ~/.vim/config/vscode-neovim/vscode.vim -i NONE +PlugInstall +quitall
  fi
  log "\nInstalled neovim and plugins"
}

install-swap() {
  if [[ $PLATFORM != linux ]]; then
    log 'Unsupported platform..'
    return 1
  fi
  local g="${1:-4}"
  log "Installing ${g}G swapfile.."
  sudo swapoff /swapfile || true
  sudo rm -f /swapfile
  sudo dd if=/dev/zero of=/swapfile count=$((g * 1024)) bs=1MiB &
  if [[ $PACKAGE_MANAGER = apt-get ]]; then
    log 'Installing earlyoom..'
    sudo env DEBIAN_FRONTEND=noninteractive apt-get install -y earlyoom
  fi
  wait
  sudo chmod 600 /swapfile && sudo mkswap /swapfile && sudo swapon /swapfile
  grep -qxF '/swapfile swap swap defaults 0 0' /etc/fstab || echo '/swapfile swap swap defaults 0 0' | sudo tee -a /etc/fstab
  free -h
}

install-ramdisk() {
  if [[ $PLATFORM != darwin ]]; then
    log 'Unsupported platform..'
    return 1
  fi
  local g="${1:-4}" label=local.tmpfs.tmp plist
  plist=/Library/LaunchDaemons/$label.plist
  log "Installing ${g}G ramdisk on /private/tmp.."
  sudo tee "$plist" > /dev/null << EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>Label</key><string>$label</string>
  <key>ProgramArguments</key>
  <array>
    <string>/bin/sh</string><string>-c</string>
    <string>/sbin/mount | /usr/bin/grep -q 'on /private/tmp (tmpfs' || { /sbin/mount_tmpfs -o nobrowse -s ${g}g /private/tmp &amp;&amp; /bin/chmod 1777 /private/tmp; }; /usr/bin/install -d -o $USER -m 700 /private/tmp/msedge /private/tmp/ramdisk</string>
  </array>
  <key>RunAtLoad</key><true/>
</dict>
</plist>
EOF
  sudo chown root:wheel "$plist" && sudo chmod 644 "$plist"
  sudo launchctl bootout "system/$label" 2> /dev/null || true
  sudo launchctl bootstrap system "$plist"
  rm -rf ~/Library/Caches/Microsoft\ Edge && link-file /tmp/msedge ~/Library/Caches/Microsoft\ Edge
  log "Installed ramdisk on /private/tmp"
}

install-pm2() {
  if [[ $PLATFORM != linux ]]; then
    log 'Unsupported platform..'
    return 1
  fi
  npm install -g pm2
  pm2 set pm2:autodump true
  sudo "$(mise which node)" "$(npm -g prefix)/bin/pm2" startup systemd -u "$USER" --hp "$HOME"
}

install-google-chrome() {
  if builtin command -v google-chrome > /dev/null 2>&1 || compgen -G "$HOME/.cache/ms-playwright/chromium-*/chrome-linux/chrome" > /dev/null; then
    log 'Google Chrome already installed, skipping..'
  elif [[ $PLATFORM:$PACKAGE_MANAGER:$ARCHITECTURE = linux:yum:x86_64 ]]; then
    wget https://dl.google.com/linux/direct/google-chrome-stable_current_x86_64.rpm
    sudo yum localinstall -y google-chrome-stable_current_x86_64.rpm
    rm -f google-chrome-stable_current_x86_64.rpm
  elif [[ $PLATFORM:$PACKAGE_MANAGER:$ARCHITECTURE = linux:apt-get:x86_64 ]]; then
    curl -fsSL https://dl.google.com/linux/linux_signing_key.pub | sudo gpg --dearmor -o /usr/share/keyrings/google-chrome.gpg
    echo "deb [arch=amd64 signed-by=/usr/share/keyrings/google-chrome.gpg] http://dl.google.com/linux/chrome/deb/ stable main" | sudo tee /etc/apt/sources.list.d/google-chrome.list
    sudo apt-get update && sudo env DEBIAN_FRONTEND=noninteractive apt-get install -y google-chrome-stable
  elif [[ $PLATFORM = linux ]]; then
    npx -y playwright install --with-deps chromium
  fi
}

install-claude-code() {
  if ! builtin command -v claude > /dev/null 2>&1; then curl -fsSL https://claude.ai/install.sh | bash; fi
  npm install -g ccstatusline@latest
  if [[ ${1:-} = update ]]; then
    claude update
    claude plugin marketplace list --json | jq -r '.[].name' | xargs -n1 claude plugin marketplace update
    claude plugin list --json | jq -r '.[].id' | xargs -n1 claude plugin update
    npx -y skills update --global --yes
    npx -y skills update --project --yes
    return $?
  fi
  append-once '/.claude/' ~/.gitignore
  link-file ~/.vim/config/claude/CLAUDE.md ~/.claude/CLAUDE.md --relative
  link-file ~/.vim/config/claude/agents ~/.claude/agents --relative
  link-file ~/.vim/config/claude/settings.json ~/.claude/settings.json --relative
  link-file ~/.vim/config/claude/keybindings.json ~/.claude/keybindings.json --relative
  link-file ~/.vim/config/claude/ccstatusline ~/.config/ccstatusline --relative
  link-file ~/.claude/skills ~/.agents/skills --relative  # for codex
  claude plugin marketplace add anthropics/claude-plugins-official
  claude plugin install code-review@claude-plugins-official
  claude plugin install skill-creator@claude-plugins-official
  claude plugin install typescript-lsp@claude-plugins-official
  claude plugin marketplace add ayghri/i-have-adhd && claude plugin install i-have-adhd@i-have-adhd && claude plugin disable i-have-adhd
  claude plugin marketplace add nextlevelbuilder/ui-ux-pro-max-skill && claude plugin install ui-ux-pro-max@ui-ux-pro-max-skill && claude plugin disable ui-ux-pro-max
  # https://github.com/phuryn/pm-skills
  # npx -y skills add mattpocock/skills --agent claude-code --yes --global
  # npx -y skills add blader/humanizer --agent claude-code --yes --global
  # npx -y skills add danyuchn/asd-ste100-skill --agent claude-code --yes --global
  # npx -y skills add GoogleChrome/modern-web-guidance --agent claude-code --yes
  # npx -y skills add Leonxlnx/taste-skill --agent claude-code --yes
  # npx -y skills add zarazhangrui/frontend-slides --agent claude-code --yes
  # npx -y skills add tt-a1i/archify --agent claude-code --yes  # alternative: https://github.com/yizhiyanhua-ai/fireworks-tech-graph, https://github.com/oh-my-mermaid/oh-my-mermaid
  # npx -y skills add heygen-com/hyperframes --agent claude-code --yes  # alternative?: alchaincyf/huashu-design, https://github.com/aaitor/skill-video-studio
  # npx -y skills add janestreet/agent_skills --agent claude-code --yes  # socratic-tutor
  # npx -y skills add vercel-labs/agent-skills --skill vercel-react-best-practices --agent claude-code --yes
  # npx -y skills add shadcn-ui/ui --agent claude-code --yes
  # bin install https://github.com/wdhwg001/csift && npx -y skills add wdhwg001/csift --agent claude-code --yes --global  # alternative: https://github.com/emberian/cv
  log "\nInstalled Claude Code, to resume sessions on herdr restart, run: ${YELLOW}herdr integration install claude"
  log "Installing MCPs and bedrock key.."
  claude mcp add --scope user --transport http context7 https://mcp.context7.com/mcp
  if install-google-chrome 2> /dev/null; then
    npm install -g chrome-devtools-mcp@latest
    if [[ $PLATFORM = darwin ]]; then
      link-file ~/.vim/config/claude/optional-skills/chrome-profile ~/.claude/skills/chrome-profile --relative
      claude mcp add -s user chrome-profile -- chrome-devtools-mcp --browserUrl http://127.0.0.1:9222 --no-usage-statistics
    else
      claude mcp add -s user chrome-devtools -- chrome-devtools-mcp --headless --isolated --no-sandbox --no-usage-statistics
    fi
    # npm install -g @playwright/cli@latest && npx -y skills add https://github.com/microsoft/playwright-cli --skill playwright-cli --agent claude-code --yes --global && append-once '/.playwright-cli/' ~/.gitignore
  fi
  if [[ $PLATFORM = darwin ]]; then
    managed_settings='/Library/Application Support/ClaudeCode/managed-settings.json'
  else
    managed_settings='/etc/claude-code/managed-settings.json'
  fi
  if ! grep -q AWS_BEARER_TOKEN_BEDROCK "$managed_settings" 2>/dev/null; then
    sudo mkdir -p "$(dirname "$managed_settings")"
    echo '{"env":{"AWS_BEARER_TOKEN_BEDROCK":""}}' | sudo tee "$managed_settings"
    log "${BG_RED}TODO${CYAN}: update bedrock key in ${YELLOW}$managed_settings"
  fi
}

install-pi() {
  log "Installing pi and plugins.."
  curl -fsSL https://pi.dev/install.sh | sh
  pi install npm:pi-token-speed  # for omp: omp plugin install @aisensiy/pi-live-speed
  pi install npm:pi-input-history
  pi install npm:pi-powerline-footer
  pi install npm:pi-web-access
  pi install npm:pi-goal-x
  log "Installed pi and plugins"
}

install-k3s() {
  curl -sfL https://get.k3s.io | sh -s - --write-kubeconfig-mode=644
  kubectl completion zsh > ~/.vim/config/zsh/completions/_kubectl
  mise use -g k9s helm stern
  mise x -- k9s completion zsh > ~/.vim/config/zsh/completions/_k9s  # alternative: https://github.com/Ramilito/kubectl.nvim, https://github.com/p10node/k10s
  mise x -- helm completion zsh > ~/.vim/config/zsh/completions/_helm
  mise x -- stern --completion zsh > ~/.vim/config/zsh/completions/_stern
  mkdir -p ~/.kube && cp /etc/rancher/k3s/k3s.yaml ~/.kube/config && chmod 600 ~/.kube/config
  export KUBECONFIG="$HOME/.kube/config" && append-once 'export KUBECONFIG="$HOME/.kube/config"' ~/.bashrc ~/.zshrc
  log 'Installed k3s, k9s, helm, stern'
}

install-ssh-key() {
  if [[ -f ~/.ssh/id_ed25519 ]]; then  # shellcheck disable=2088
    log '~/.ssh/id_ed25519 already exists, skipping..'
    return 0
  fi
  ssh-keygen -t ed25519 -C '' -N '' -f ~/.ssh/id_ed25519 && ssh-keygen -y -f ~/.ssh/id_ed25519
  log "Copy public key and add it in ${YELLOW}https://github.com/settings/keys"
}

default-install() {
  log "Installing for $OSTYPE"
  install devtools dotfiles

  log 'Installing zsh plugins..'

  { # zsh -ic 'exit' &; conflicts when ~/.vim/bin/$tool calls exec
    if [[ ! -e ~/.local/zim/zimfw.zsh ]]; then curl -fsSL --create-dirs -o ~/.local/zim/zimfw.zsh https://github.com/zimfw/zimfw/releases/latest/download/zimfw.zsh; fi
    GITSTATUS_CACHE_DIR="${XDG_CACHE_HOME:-$HOME/.cache}/p10k-term/gitstatus" ZDOTDIR=~/.vim/config/zsh ZIM_HOME=~/.local/zim zsh -c 'source ~/.local/zim/zimfw.zsh init'
  } &

  if [[ $OSTYPE = linux-android ]]; then
    wait
    log 'Finished package installs for termux. Setting up file access and styles (use dark monokai or dracula)'
    termux-style
    termux-setup-storage && sleep 5 && cp --preserve=links -r ~/storage/downloads ~/downloads
    sed -i 's/#\?setopt NO_CASE_GLOB/#setopt NO_CASE_GLOB/' "$HOME/.local/zim/modules/completion/init.zsh"  # https://github.com/zimfw/zimfw/issues/482#issuecomment-1288943906
  else
    install node &
    install tmux &
    install neovim &
    for tool in yazi rg fd fzf bat lazygit delta; do ~/.vim/bin/$tool --version & done; wait
  fi

  install ssh-key
  sudo chsh -s "$(which zsh)" "$(whoami)" || true
  log '\nDefault shell will be zsh after re-login'
  log "${YELLOW}SHELL=$(which zsh) exec zsh  ${BLACK}# run zsh now"
  log '\nFinished, exiting..'
}

case $1 in
  '')         default-install ;;
  install)    "$@" ;;
  detect-env) detect-env ;;
  *)          usage ;;
esac
