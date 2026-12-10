# Neovim Setup

Personal Neovim configuration (`lazy.nvim`) targeting Neovim 0.13+.

## Installation

Clone this repository into `~/.config/nvim`:

```bash
git clone https://github.com/DeodatoBastos/nvim-setup.git ~/.config/nvim
```

Then launch Neovim so `lazy.nvim` installs plugins automatically:

```bash
nvim
```

To build Neovim from source, clone the official [neovim](https://github.com/neovim/neovim) repository into `~/neovim`.

## Language Providers (Optional)

* **Python 3 (`uv`)**: `lua/settings/set.lua` automatically detects `~/.local/share/nvim/venv/bin/python`:
  ```bash
  uv venv ~/.local/share/nvim/venv
  uv pip install --python ~/.local/share/nvim/venv/bin/python pynvim
  ```
* **Node.js**:
  ```bash
  npm install -g neovim
  ```
* **Ruby**:
  ```bash
  gem install --user-install neovim
  ```
* **Perl (`~/perl5`)**:
  ```bash
  cpanm --local-lib=~/perl5 local::lib App::cpanminus
  cpanm --local-lib=~/perl5 --notest Neovim::Ext
  ```

Verify all providers inside Neovim with `:checkhealth vim.provider`.

## Antigravity Kitty Split Integration

When running Neovim inside Kitty with remote control enabled (`allow_remote_control yes` and `listen_on unix:/tmp/mykitty`), `<leader>a` controls a per-tab Antigravity (`agy`) Kitty split:

* `<leader>aa` (Normal) — Open or focus a vertical Antigravity split
* `<leader>ah` (Normal) — Open or focus a horizontal Antigravity split
* `<leader>as` (Normal / Visual) — Send the current file or visual line range (`@path` / `@path:start-end`) to the split
* `<leader>ac` (Normal) — Close the Antigravity split in the current Kitty tab

## Neovim Release Updater (`nvim-update`)

If you build Neovim from source in `~/neovim`, install the `nvim-update` CLI and daily `systemd --user` notification timer with one command:

```bash
~/.config/nvim/scripts/install-nvim-update.sh
```

This creates the `~/.local/bin/nvim-update` symlink, copies the systemd unit files into `~/.config/systemd/user/`, and enables `nvim-update-check.timer` (checks daily and sends a `notify-send` alert only when a newer `vX.Y.Z` release tag is available).

### Commands

* `nvim-update` — fetches tags, checks out the latest `vX.Y.Z` release if newer, and runs `sudo make CMAKE_BUILD_TYPE=Release install`
* `nvim-update --check` — checks whether a newer release tag is available
* `nvim-update --notify` — sends a desktop notification only when a newer release exists (used by `nvim-update-check.timer`)
* `nvim-update --tag v0.13.0 --force` — build and reinstall a specific tag

## Tests

```bash
python3 -m unittest discover -s tests -p 'test_*.py'
nvim --headless -u NONE --cmd "set rtp+=." -l tests/antigravity_kitty_spec.lua
nvim --headless -u NONE --cmd "set rtp+=." -l tests/env_path_spec.lua
```
