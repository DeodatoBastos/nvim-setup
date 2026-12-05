---@class KittyExecResult
---@field code integer
---@field stdout string
---@field stderr string

---@class KittyDeps
---@field run fun(argv: string[], stdin?: string): KittyExecResult
---@field getenv fun(name: string): string|nil
---@field is_executable fun(bin: string): boolean
---@field getcwd fun(): string
---@field notify fun(msg: string, level: integer)
---@field get_context fun(): { path: string, start_line: integer|nil, end_line: integer|nil }

---@class KittyWindowInfo
---@field id integer
---@field user_vars table<string, string>|nil

---@class KittyTabInfo
---@field windows KittyWindowInfo[]|nil

---@class KittyOsWindowInfo
---@field tabs KittyTabInfo[]|nil

local M = {}

local ANTIGRAVITY_VAR_KEY = "antigravity"
local ANTIGRAVITY_VAR_VAL = "true"
local SPLIT_BIAS = "40"

---@param argv string[]
---@param stdin? string
---@return KittyExecResult
local function default_run(argv, stdin)
    local result = vim.system(argv, { text = true, stdin = stdin }):wait()
    return {
        code = result.code or 1,
        stdout = result.stdout or "",
        stderr = result.stderr or "",
    }
end

---@param bin string
---@return boolean
local function default_is_executable(bin)
    return vim.fn.executable(bin) == 1
end

---@return { path: string, start_line: integer|nil, end_line: integer|nil }
local function default_get_context()
    local path = vim.api.nvim_buf_get_name(0)
    local mode = vim.fn.mode()
    if mode ~= "v" and mode ~= "V" and mode ~= "\22" then
        return { path = path, start_line = nil, end_line = nil }
    end
    local start_line = vim.fn.line("v")
    local end_line = vim.fn.line(".")
    local esc = vim.api.nvim_replace_termcodes("<Esc>", true, false, true)
    vim.api.nvim_feedkeys(esc, "nx", false)
    if start_line > end_line then
        start_line, end_line = end_line, start_line
    end
    return { path = path, start_line = start_line, end_line = end_line }
end

---@param overrides? KittyDeps
---@return KittyDeps
local function resolve_deps(overrides)
    local defaults = {
        run = default_run,
        getenv = os.getenv,
        is_executable = default_is_executable,
        getcwd = vim.fn.getcwd,
        notify = vim.notify,
        get_context = default_get_context,
    }
    if not overrides then
        return defaults
    end
    return vim.tbl_extend("force", defaults, overrides)
end

---@param deps KittyDeps
---@return string|nil, string|nil
local function resolve_kitty_env(deps)
    local win_id = deps.getenv("KITTY_WINDOW_ID")
    local listen_on = deps.getenv("KITTY_LISTEN_ON")
    if not win_id or win_id == "" then
        deps.notify("Antigravity Kitty split requires KITTY_WINDOW_ID (run Neovim inside Kitty).", vim.log.levels.WARN)
        return nil, nil
    end
    if not deps.is_executable("kitty") then
        deps.notify("kitty executable not found in PATH.", vim.log.levels.ERROR)
        return nil, nil
    end
    return win_id, listen_on
end

---@param listen_on string|nil
---@param subcommand string[]
---@return string[]
local function build_kitty_cmd(listen_on, subcommand)
    local argv = { "kitty", "@" }
    if listen_on and listen_on ~= "" then
        table.insert(argv, "--to")
        table.insert(argv, listen_on)
    end
    vim.list_extend(argv, subcommand)
    return argv
end

---@param windows KittyWindowInfo[]
---@return integer|nil
local function find_marked_window(windows)
    for _, win in ipairs(windows) do
        local vars = win.user_vars
        if vars and vars[ANTIGRAVITY_VAR_KEY] == ANTIGRAVITY_VAR_VAL then
            return win.id
        end
    end
    return nil
end

---@param tabs KittyTabInfo[]
---@return integer|nil
local function find_marked_window_in_tabs(tabs)
    for _, tab in ipairs(tabs) do
        local matched = find_marked_window(tab.windows or {})
        if matched then
            return matched
        end
    end
    return nil
end

---@param stdout string
---@return integer|nil
local function parse_marked_window_id(stdout)
    local ok, os_windows = pcall(vim.json.decode, stdout)
    if not ok or type(os_windows) ~= "table" then
        return nil
    end
    for _, os_win in ipairs(os_windows) do
        local matched = find_marked_window_in_tabs(os_win.tabs or {})
        if matched then
            return matched
        end
    end
    return nil
end

---Find an existing Antigravity Kitty window in the current Neovim tab.
---Example: `local id = require("deodato.utils.antigravity_kitty").find_split_window_id()`
---@param overrides? KittyDeps
---@return integer|nil
function M.find_split_window_id(overrides)
    local deps = resolve_deps(overrides)
    local win_id, listen_on = resolve_kitty_env(deps)
    if not win_id then
        return nil
    end
    local argv = build_kitty_cmd(listen_on, { "ls", "--match-tab=window_id:" .. win_id })
    local res = deps.run(argv)
    if res.code ~= 0 then
        return nil
    end
    return parse_marked_window_id(res.stdout)
end

---Format a buffer path and optional visual line range as an Antigravity `@file` reference.
---Example: `require("deodato.utils.antigravity_kitty").format_context_reference("/p/a.lua", "/p", 1, 5)`
---@param path string
---@param cwd string
---@param start_line integer|nil
---@param end_line integer|nil
---@return string|nil
function M.format_context_reference(path, cwd, start_line, end_line)
    if not path or path == "" then
        return nil
    end
    local prefix = cwd:gsub("/+$", "") .. "/"
    local display = vim.startswith(path, prefix) and path:sub(#prefix + 1) or path
    if start_line and end_line then
        return string.format("@%s:%d-%d ", display, start_line, end_line)
    end
    return string.format("@%s ", display)
end

---@param location "vsplit"|"hsplit"
---@param win_id string
---@param cwd string
---@return string[]
local function build_launch_args(location, win_id, cwd)
    -- Pass --copy-env so agy inherits PATH (uv/pyenv/nvm) from Neovim's shell.
    return {
        "launch",
        "--type=window",
        "--location=" .. location,
        "--bias=" .. SPLIT_BIAS,
        "--cwd=" .. cwd,
        "--copy-env",
        "--match=window_id:" .. win_id,
        "--var=" .. ANTIGRAVITY_VAR_KEY .. "=" .. ANTIGRAVITY_VAR_VAL,
        "--title=Antigravity",
        "agy",
    }
end

---@param location "vsplit"|"hsplit"
---@param win_id string
---@param listen_on string|nil
---@param deps KittyDeps
---@return integer|nil
local function launch_split(location, win_id, listen_on, deps)
    if not deps.is_executable("agy") then
        deps.notify("agy executable not found in PATH.", vim.log.levels.ERROR)
        return nil
    end
    local argv = build_kitty_cmd(listen_on, build_launch_args(location, win_id, deps.getcwd()))
    local res = deps.run(argv)
    if res.code ~= 0 then
        deps.notify("Failed to launch Antigravity Kitty split: " .. res.stderr, vim.log.levels.ERROR)
        return nil
    end
    return tonumber(vim.trim(res.stdout))
end

---Focus an existing Antigravity split in the current Kitty tab or launch a new one.
---Example: `require("deodato.utils.antigravity_kitty").open_or_focus("vsplit")`
---@param location? "vsplit"|"hsplit"
---@param overrides? KittyDeps
---@return integer|nil
function M.open_or_focus(location, overrides)
    local split_location = location or "vsplit"
    if split_location ~= "vsplit" and split_location ~= "hsplit" then
        error("Invalid Kitty split location: " .. tostring(split_location) .. " (expected 'vsplit' or 'hsplit')")
    end
    local deps = resolve_deps(overrides)
    local win_id, listen_on = resolve_kitty_env(deps)
    if not win_id then
        return nil
    end
    local existing_id = M.find_split_window_id(deps)
    if existing_id then
        deps.run(build_kitty_cmd(listen_on, { "focus-window", "--match=id:" .. existing_id }))
        return existing_id
    end
    return launch_split(split_location, win_id, listen_on, deps)
end

---Focus or launch a vertical Antigravity Kitty split in the current tab.
---Example: `require("deodato.utils.antigravity_kitty").open_vsplit()`
---@param overrides? KittyDeps
---@return integer|nil
function M.open_vsplit(overrides)
    return M.open_or_focus("vsplit", overrides)
end

---Focus or launch a horizontal Antigravity Kitty split in the current tab.
---Example: `require("deodato.utils.antigravity_kitty").open_hsplit()`
---@param overrides? KittyDeps
---@return integer|nil
function M.open_hsplit(overrides)
    return M.open_or_focus("hsplit", overrides)
end

---Close the Antigravity Kitty split in the current tab if one exists.
---Example: `require("deodato.utils.antigravity_kitty").close_split()`
---@param overrides? KittyDeps
---@return boolean
function M.close_split(overrides)
    local deps = resolve_deps(overrides)
    local win_id, listen_on = resolve_kitty_env(deps)
    if not win_id then
        return false
    end
    local existing_id = M.find_split_window_id(deps)
    if not existing_id then
        deps.notify("No Antigravity split open in this Kitty tab.", vim.log.levels.INFO)
        return false
    end
    local res = deps.run(build_kitty_cmd(listen_on, { "close-window", "--match=id:" .. existing_id }))
    return res.code == 0
end

---@param target_id integer
---@param text string
---@param listen_on string|nil
---@param deps KittyDeps
---@return boolean
local function send_and_focus(target_id, text, listen_on, deps)
    -- Use --stdin so special characters in paths are never escape-decoded by Kitty.
    local send_argv = build_kitty_cmd(listen_on, { "send-text", "--match=id:" .. target_id, "--stdin" })
    local res = deps.run(send_argv, text)
    deps.run(build_kitty_cmd(listen_on, { "focus-window", "--match=id:" .. target_id }))
    return res.code == 0
end

---Send the current file path or visual line range to the Antigravity Kitty split.
---Example: `require("deodato.utils.antigravity_kitty").send_context()`
---@param overrides? KittyDeps
---@return boolean
function M.send_context(overrides)
    local deps = resolve_deps(overrides)
    local win_id, listen_on = resolve_kitty_env(deps)
    if not win_id then
        return false
    end
    local ctx = deps.get_context()
    local ref = M.format_context_reference(ctx.path, deps.getcwd(), ctx.start_line, ctx.end_line)
    if not ref then
        deps.notify("Current buffer has no file path to send.", vim.log.levels.WARN)
        return false
    end
    local existing_id = M.find_split_window_id(deps)
    if not existing_id then
        launch_split("vsplit", win_id, listen_on, deps)
        deps.notify("Launched Antigravity split; run send again once the prompt is ready.", vim.log.levels.INFO)
        return false
    end
    return send_and_focus(existing_id, ref, listen_on, deps)
end

return M
