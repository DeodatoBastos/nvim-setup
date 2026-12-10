# Neovim Setup

If you would like to use it, just need to clone it into `.config` folder:

```bash
cd ~/.config/
git clone https://github.com/DeodatoBastos/nvim-setup.git
```

after this just need to run Neovim:

```bash
nvim
```

To install `neovim` check the official [repo](https://github.com/neovim/neovim)

## Neovim Release Updater

If you build Neovim from source in `~/neovim`, install `nvim-update` and the daily `systemd --user` update notification timer with:

```bash
~/.config/nvim/scripts/install-nvim-update.sh
```

Commands:

* `nvim-update` — fetches tags, checks out the latest `vX.Y.Z` release if newer, and runs `sudo make CMAKE_BUILD_TYPE=Release install`
* `nvim-update --check` — checks whether a newer release tag is available
* `nvim-update --notify` — sends a desktop notification only when a newer release exists (used by `nvim-update-check.timer`)
