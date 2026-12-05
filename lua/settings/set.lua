vim.opt.nu = true
vim.opt.relativenumber = true

vim.opt.tabstop = 4
vim.opt.softtabstop = 4
vim.opt.shiftwidth = 4
vim.opt.expandtab = true

vim.opt.smartindent = true

vim.opt.wrap = false

vim.opt.swapfile = false
vim.opt.backup = false
vim.opt.undofile = true

vim.opt.hlsearch = false
vim.opt.incsearch = true

vim.opt.termguicolors = true

vim.opt.scrolloff = 8
-- vim.opt.signcolumn = "yes"
vim.opt.isfname:append("@-@")
vim.opt.showmode = false
vim.opt.mousemoveevent = true
vim.opt.cursorline = true
vim.opt.updatetime = 50
vim.opt.completeopt = { "menuone", "noselect" }
vim.opt.hidden = true
-- vim.opt.clipboard:append("unnamedplus")
-- vim.g.clipboard = {
--     name = "OSC 52",
--     copy = {
--         ["+"] = require("vim.ui.clipboard.osc52").copy("+"),
--         ["*"] = require("vim.ui.clipboard.osc52").copy("*"),
--     },
--     paste = {
--         ["+"] = require("vim.ui.clipboard.osc52").paste("+"),
--         ["*"] = require("vim.ui.clipboard.osc52").paste("*"),
--     },
-- }
-- vim.g.clipboard = {
--   name = 'kitty',
--   copy = {
--     ['+'] = 'kitty +kitten clipboard',
--     ['*'] = 'kitty +kitten clipboard',
--   },
--   paste = {
--     ['+'] = 'kitty +kitten clipboard --get-clipboard',
--     ['*'] = 'kitty +kitten clipboard --get-clipboard',
--   },
--   cache_enabled = 1,
-- }

local env_path = require("deodato.utils.env_path")

-- Ensure user-installed binaries (kitten, agy, uv) are on PATH even when Neovim
-- is launched directly from Kitty (e.g. edit_config_file / F5) without an interactive shell.
local home_dir = (vim.uv or vim.loop).os_homedir()
if home_dir and home_dir ~= "" then
    vim.env.PATH = env_path.prepend_colon_entry(vim.env.PATH, home_dir .. "/.local/bin")
end

---@param data_dir string
---@param is_executable fun(path: string): boolean
---@return string|nil
local function resolve_nvim_python_host(data_dir, is_executable)
    if data_dir == "" then
        return nil
    end
    local candidate = data_dir .. "/venv/bin/python"
    if not is_executable(candidate) then
        return nil
    end
    return candidate
end

-- Dedicated uv-managed virtualenv for Neovim's Python 3 provider (pynvim).
local nvim_data_dir = vim.fn.stdpath("data") --[[@as string]]
local nvim_python_host = resolve_nvim_python_host(nvim_data_dir, function(path)
    return vim.fn.executable(path) == 1
end)
if nvim_python_host then
    vim.g.python3_host_prog = nvim_python_host
end

vim.g.ruby_host_prog = vim.fn.expand("~") .. "/.local/share/gem/ruby/3.3.0/bin/neovim-ruby-host"

local perl5_dir = vim.fn.expand("~") .. "/perl5"
local perl5_lib = perl5_dir .. "/lib/perl5"
vim.env.PERL5LIB = env_path.prepend_colon_entry(vim.env.PERL5LIB, perl5_lib)
vim.env.PERL_LOCAL_LIB_ROOT = env_path.prepend_colon_entry(vim.env.PERL_LOCAL_LIB_ROOT, perl5_dir)
vim.env.PERL_MB_OPT = '--install_base "' .. perl5_dir .. '"'
vim.env.PERL_MM_OPT = "INSTALL_BASE=" .. perl5_dir

vim.opt.conceallevel = 2
vim.opt.concealcursor = "nvc"

-- vim.opt.spelllang = { "en_us", "fr" }
-- vim.opt.spelllang = { "en_us" }
-- vim.opt.spell = true

vim.opt.shell = "/bin/zsh"

vim.ui.open = function(url)
    vim.notify("Server environment: Cannot open " .. url, vim.log.levels.INFO)
end
