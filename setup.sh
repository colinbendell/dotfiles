#!/usr/bin/env zsh
set -e

cd $HOME

# Configuration
DOTFILES_REPO="https://github.com/colinbendell/dotfiles.git"
DOTFILES_DIR="$HOME/.dotfiles"
ZSH_CUSTOM=${ZSH_CUSTOM:-$HOME/.oh-my-zsh/custom}
alias dotfiles='/usr/bin/git --git-dir=$HOME/.dotfiles/ --work-tree=$HOME'

curl_install() {
  local name="$1"
  local install_path="$2"
  local url="$3"

  if [ -e "$install_path" ]; then
    echo "SKIP: $name"
  else
    sh -c "$(curl -fsSL $url)" "" --unattended
    echo "✅ $name"
  fi
}

git_clone() {
  local name="$1"
  local repo_url="$2"
  local install_path="$3"

  if [ -d "$install_path" ]; then
    echo "SKIP: $name"
  else
    git clone --single-branch --depth=1 "$repo_url" "$install_path"
    echo "✅ $name"
  fi
}

# Clone dotfiles repository if not already present
if [ ! -d "$DOTFILES_DIR" ]; then
  git clone --bare "$DOTFILES_REPO" "$DOTFILES_DIR"
  for file in $(git --git-dir=$DOTFILES_DIR --work-tree=$HOME log --pretty=format: --name-only --diff-filter=A|grep -v "^$"|sort -u); do
    if [ -f "$HOME/$file" ]; then
      mv "$HOME/${file}" "$HOME/${file}.$( date +%Y-%m-%dT%H:%M:%S ).backup"
      echo "⚠️  BACKUP: ${file}.$( date +%Y-%m-%dT%H:%M:%S ).backup"
    fi
  done
  git --git-dir=$DOTFILES_DIR --work-tree=$HOME checkout
else
  echo "SKIP: Dotfiles repository already exists"
fi

if [ ! -f "$HOME/.gitconfig.local" ]; then
  GIT_NAME=''
  GIT_EMAIL=''
  vared -p "Enter your name: " GIT_NAME
  vared -p "Enter your email: " GIT_EMAIL

  # Use an existing public key if there is one, otherwise create an ed25519 key
  SSH_KEY_PATH=$(ls "$HOME"/.ssh/*.pub 2>/dev/null | head -1)
  if [ -z "$SSH_KEY_PATH" ]; then
    echo "Creating ~/.ssh/id_mldsa44_ed25519"
    ssh-keygen -t mldsa44-ed25519 -C "$GIT_EMAIL" -f "$HOME/.ssh/id_mldsa44_ed25519" -N ""
    SSH_KEY_PATH="$HOME/.ssh/id_mldsa44_ed25519.pub"
  fi

  echo "✅ Creating .gitconfig.local"
  cat <<EOL > $HOME/.gitconfig.local
[user]
  name = $GIT_NAME
  email = $GIT_EMAIL
  signingkey = $SSH_KEY_PATH
EOL
else
  echo "SKIP: .gitconfig.local already exists"
fi

# Install oh-my-zsh
[[ -f ~/.zshrc.pre-oh-my-zsh ]] && rm -rf ~/.zshrc.pre-oh-my-zsh
curl_install "Oh My Zsh" $HOME/.oh-my-zsh "https://raw.githubusercontent.com/ohmyzsh/ohmyzsh/master/tools/install.sh"
[[ -f ~/.zshrc.pre-oh-my-zsh ]] && mv -f ~/.zshrc.pre-oh-my-zsh ~/.zshrc

# Install zsh plugins and themes
git_clone "zsh-autosuggestions" "https://github.com/zsh-users/zsh-autosuggestions" "$ZSH_CUSTOM/plugins/zsh-autosuggestions"
git_clone "zsh-syntax-highlighting" "https://github.com/zsh-users/zsh-syntax-highlighting.git" "$ZSH_CUSTOM/plugins/zsh-syntax-highlighting"
git_clone "zsh-bat" "https://github.com/fdellwing/zsh-bat.git" "$ZSH_CUSTOM/plugins/zsh-bat"
git_clone "you-should-use" "https://github.com/MichaelAquilina/zsh-you-should-use.git" "$ZSH_CUSTOM/plugins/you-should-use"
git_clone "powerlevel10k" "https://github.com/romkatv/powerlevel10k.git" "$ZSH_CUSTOM/themes/powerlevel10k"

git_clone "oh-my-tmux" "https://github.com/gpakosz/.tmux.git" "$HOME/.tmux"
if [ ! -f "$HOME/.tmux.conf" ]; then
  ln -s -f .tmux/.tmux.conf
  echo "✅ linking tmux.conf"
fi
if [[ "$OSTYPE" == "darwin"* ]]; then
  # Install packages via Homebrew (macOS only)
  curl_install "Homebrew" "/opt/homebrew/bin/brew" "https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh"

  if [ -f "Brewfile" ]; then
    echo "✅ Homebrew packages"
    brew bundle
  fi
else
  # Linux: no Homebrew. Use mise to fetch prebuilt CLI binaries (cross-arch, no
  # compiler needed). Installing via mise keeps them on the PATH that
  # `mise activate` already sets up in .zshrc.
  curl_install "mise" "$HOME/.local/bin/mise" "https://mise.run"
  MISE="$HOME/.local/bin/mise"
  [ -x "$MISE" ] || MISE=$(command -v mise)
  if [ -x "$MISE" ]; then
    echo "✅ CLI tools via mise"
    "$MISE" use -g bat eza zoxide delta atuin
  fi
fi

if [ "$SHELL" != "$(which zsh)" ]; then
  echo "✅ Setting zsh as default shell"
  chsh -s $(which zsh)
fi

echo "done."

