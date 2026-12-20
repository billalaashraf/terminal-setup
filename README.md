# terminal-setup

One script to give any Mac the same terminal setup: **iTerm2 or Ghostty**,
**Oh My Zsh** with **Powerlevel10k**, autosuggestions, syntax highlighting,
a Nerd Font, modern CLI tools and a matching colour theme.

```sh
git clone https://github.com/billalaashraf/terminal-setup.git
cd terminal-setup
./install.sh
```

## What you get

| | |
| --- | --- |
| **Terminal** | [iTerm2](https://iterm2.com) or [Ghostty](https://ghostty.org), your choice |
| **Shell** | zsh + [Oh My Zsh](https://ohmyz.sh) |
| **Prompt** | [Powerlevel10k](https://github.com/romkatv/powerlevel10k): two-line, classic style, with git status, run time and clock |
| **Plugins** | `git`, [zsh-autosuggestions](https://github.com/zsh-users/zsh-autosuggestions), [zsh-syntax-highlighting](https://github.com/zsh-users/zsh-syntax-highlighting) |
| **Tools** | [zoxide](https://github.com/ajeetdsouza/zoxide) (`z` smart cd), [eza](https://github.com/eza-community/eza) (`ls` with icons), [fzf](https://github.com/junegunn/fzf) (Ctrl-R history, Ctrl-T file search) |
| **Font** | MesloLGS Nerd Font |
| **Colours** | Material Design Colors, plus eight Monokai Pro themes for Ghostty |

### Handy aliases

| Command | Does |
| --- | --- |
| `ll` | Long listing with hidden files, icons and git status |
| `la` | All files with icons |
| `lt` | Tree view, two levels deep |
| `z <dir>` / `zi` | Jump to a frequently used folder / pick one interactively |
| `python`, `pip` | `python3`, `pip3` |

## Requirements

- macOS (Apple Silicon or Intel)
- An administrator account, if Homebrew isn't installed yet
- An internet connection

Everything else, including Homebrew, is installed by the script.

## Usage

```sh
./install.sh                     # interactive
./install.sh --terminal iterm2   # install and configure iTerm2
./install.sh --terminal ghostty  # install and configure Ghostty
./install.sh --yes               # no questions asked
./install.sh --help
```

How the terminal is chosen:

1. If you pass `--terminal`, that one is used.
2. If iTerm2 or Ghostty is already installed, it is configured. If both are, both are.
3. Otherwise you are asked to pick iTerm2, Ghostty, or skip the terminal and
   only set up the shell. With `--yes`, Ghostty is installed.

Other terminals (WezTerm, Alacritty, kitty, Warp, Hyper, Tabby, Rio) are
detected and reported, but not configured.

When it finishes, open a **new** terminal window or tab to see the result.

## What the script does

1. Installs [Homebrew](https://brew.sh) if missing and adds it to `~/.zprofile`.
2. Checks git is available (it comes with the Xcode Command Line Tools).
3. Installs the chosen terminal.
4. Installs `zoxide`, `eza`, `fzf` and MesloLGS Nerd Font.
5. Installs Oh My Zsh, Powerlevel10k and the plugins, or updates them if they
   are already there.
6. Installs `~/.zshrc` and `~/.p10k.zsh`.
7. Makes zsh your default shell if it isn't already.
8. Applies the terminal settings:
   - **Ghostty**: writes `~/.config/ghostty/config` and the themes. Any other
     Ghostty config file that would override it is moved aside.
   - **iTerm2**: adds a "Terminal Setup" profile and makes it the default.

### Safe to re-run

- Anything already installed is skipped.
- Any file the script would replace is first renamed to
  `<file>.backup-<timestamp>`. Nothing is deleted.
- If a step fails (for example no internet), the script stops with a clear
  message. Fix the problem and run it again.

## Repository layout

| Path | Installed to |
| --- | --- |
| `install.sh` | The installer |
| `config/zshrc` | `~/.zshrc` |
| `config/p10k.zsh` | `~/.p10k.zsh` |
| `config/ghostty/config` | `~/.config/ghostty/config` |
| `config/ghostty/themes/` | `~/.config/ghostty/themes/` |
| `config/iterm2/terminal-setup.json` | `~/Library/Application Support/iTerm2/DynamicProfiles/` |

## Customising

**Your own shell settings.** Put anything specific to one machine (aliases,
`PATH` entries, secrets) in `~/.zshrc.local`. It is loaded automatically and
never overwritten.

**Prompt.** Run `p10k configure` to redesign the prompt, or edit `~/.p10k.zsh`.

**Ghostty theme.** Change the `theme =` line in `~/.config/ghostty/config`, for
example `theme = Monokai Pro`, then press Cmd+Shift+, to reload.
`ghostty +list-themes` shows every built-in theme.

**iTerm2 appearance.** "Terminal Setup" is a Dynamic Profile, which iTerm2
reloads from its JSON file, so changes made in Settings don't stick. To
customise it, use Settings > Profiles > Other Actions > Duplicate Profile, edit
the copy and set it as default, or edit `config/iterm2/terminal-setup.json`
and re-run the script.

**Adding a tool or plugin to the shared setup.** Edit the lists at the top of
`install.sh` (`BREW_FORMULAE`, `BREW_FONTS`, `OMZ_ADDONS`). For a new Oh My Zsh
plugin, also add it to `plugins=(...)` in `config/zshrc`.

## Troubleshooting

**Icons show as boxes or question marks.** The terminal isn't using a Nerd
Font. Ghostty's default font includes the icons; in iTerm2 make sure the
profile font is "MesloLGS Nerd Font". Restart the terminal after the font is
installed.

**iTerm2 doesn't use the new profile.** iTerm2 must be closed while the script
runs, or it overwrites the setting when it quits. Quit iTerm2 (Cmd+Q) and run
`./install.sh` again, or pick "Terminal Setup" under Settings > Profiles >
Other Actions > Set as Default.

**Ghostty still shows the old colours.** Press Cmd+Shift+, to reload the
config, or restart Ghostty.

**"git isn't available".** Run `xcode-select --install`, wait for it to
finish, then run the script again.

## Undoing changes

- **Restore a file:** rename the backup back, for example
  `mv ~/.zshrc.backup-20260101-120000 ~/.zshrc`.
- **Remove Oh My Zsh:** run `uninstall_oh_my_zsh` in a zsh session.
- **Remove the iTerm2 profile:** delete
  `~/Library/Application Support/iTerm2/DynamicProfiles/terminal-setup.json`.
- **Remove apps and tools:** `brew uninstall zoxide eza fzf` and
  `brew uninstall --cask font-meslo-lg-nerd-font ghostty iterm2`.
