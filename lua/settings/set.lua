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

vim.g.python3_host_prog = os.getenv("PYENV_ROOT") .. "/versions/nvim/bin/python"
vim.g.ruby_host_prog = vim.fn.expand("~") .. "/.local/share/gem/ruby/3.3.0/bin/neovim-ruby-host"

local perl5_dir = vim.fn.expand("~") .. "/perl5"
local perl5_lib = perl5_dir .. "/lib/perl5"
if not (vim.env.PERL5LIB or ""):find(perl5_lib, 1, true) then
    vim.env.PERL5LIB = vim.env.PERL5LIB and (perl5_lib .. ":" .. vim.env.PERL5LIB) or perl5_lib
end
if not (vim.env.PERL_LOCAL_LIB_ROOT or ""):find(perl5_dir, 1, true) then
    vim.env.PERL_LOCAL_LIB_ROOT = vim.env.PERL_LOCAL_LIB_ROOT and (perl5_dir .. ":" .. vim.env.PERL_LOCAL_LIB_ROOT)
        or perl5_dir
end
vim.env.PERL_MB_OPT = '--install_base "' .. perl5_dir .. '"'
vim.env.PERL_MM_OPT = "INSTALL_BASE=" .. perl5_dir

---@param pyenv_root string|nil
---@param home_dir string|nil
---@param is_executable fun(path: string): boolean
---@return string|nil
local function resolve_pyenv_nvim_python(pyenv_root, home_dir, is_executable)
    local root = (pyenv_root and pyenv_root ~= "") and pyenv_root or (home_dir and (home_dir .. "/.pyenv"))
    if not root then
        return nil
    end
    local candidate = root .. "/versions/nvim/bin/python"
    if not is_executable(candidate) then
        return nil
    end
    return candidate
end

-- Fall back to ~/.pyenv when Neovim starts outside a shell exporting PYENV_ROOT.
local uv = vim.uv or vim.loop
local pyenv_python = resolve_pyenv_nvim_python(os.getenv("PYENV_ROOT"), uv.os_homedir(), function(path)
    return vim.fn.executable(path) == 1
end)
if pyenv_python then
    vim.g.python3_host_prog = pyenv_python
end

vim.opt.conceallevel = 2
vim.opt.concealcursor = "nvc"

-- vim.opt.spelllang = { "en_us", "fr" }
-- vim.opt.spelllang = { "en_us" }
-- vim.opt.spell = true

vim.opt.shell = "/bin/zsh"

vim.ui.open = function(url)
    vim.notify("Server environment: Cannot open " .. url, vim.log.levels.INFO)
end
