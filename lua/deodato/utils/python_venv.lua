local M = {}

local GENERIC_VENV_NAMES = {
    [".venv"] = true,
    ["venv"] = true,
}

-- Prefer .python_version (ignored by uv) before .python-version (legacy pyenv).
local SHARED_VENV_MARKERS = {
    ".python_version",
    ".python-version",
}

---@param venv_dir string
---@param is_executable fun(path: string): boolean
---@return string|nil
local function python_bin_in_venv(venv_dir, is_executable)
    if venv_dir == "" then
        return nil
    end
    local candidate = venv_dir:gsub("/+$", "") .. "/bin/python"
    if not is_executable(candidate) then
        return nil
    end
    return candidate
end

---@param path string
---@return boolean
local function default_is_executable(path)
    return vim.fn.executable(path) == 1
end

---@return string|nil
local function default_venvs_root()
    local uv = vim.uv or vim.loop
    local home = uv.os_homedir()
    return home and (home .. "/.venvs") or nil
end

---@param file_path string
---@return string|nil
local function read_first_trimmed_line(file_path)
    local handle = io.open(file_path, "r")
    if not handle then
        return nil
    end
    local first_line = handle:read("*l")
    handle:close()
    local trimmed = first_line and first_line:gsub("%s+", "") or ""
    return trimmed ~= "" and trimmed or nil
end

---@param marker string
---@param search_root string
---@param normalized_root string
---@param is_executable fun(path: string): boolean
---@return string|nil
local function resolve_marker_venv(marker, search_root, normalized_root, is_executable)
    local matches = vim.fs.find(marker, { path = search_root, upward = true, type = "file" })
    local venv_name = matches[1] and read_first_trimmed_line(matches[1]) or nil
    if not venv_name then
        return nil
    end
    local candidate = normalized_root .. "/" .. venv_name
    if not python_bin_in_venv(candidate, is_executable) then
        return nil
    end
    return candidate
end

---@param search_root string
---@param venvs_root string|nil
---@param is_executable fun(path: string): boolean
---@return string|nil
local function find_shared_venv(search_root, venvs_root, is_executable)
    if not venvs_root or venvs_root == "" then
        return nil
    end
    local normalized_root = venvs_root:gsub("/+$", "")
    for _, marker in ipairs(SHARED_VENV_MARKERS) do
        local resolved = resolve_marker_venv(marker, search_root, normalized_root, is_executable)
        if resolved then
            return resolved
        end
    end
    return nil
end

---Resolve the active, marker-pinned (`~/.venvs/<name>`), or nearest local `.venv` directory.
---Checks `$VIRTUAL_ENV`, then `.python_version`/`.python-version` under `~/.venvs`, then upward `.venv`.
---Example: `local dir = require("deodato.utils.python_venv").find_venv_dir(vim.fn.getcwd())`
---@param start_dir? string
---@param virtual_env? string|nil
---@param is_executable? fun(path: string): boolean
---@param venvs_root? string|nil
---@return string|nil
function M.find_venv_dir(start_dir, virtual_env, is_executable, venvs_root)
    local check_exec = is_executable or default_is_executable
    local env_dir = virtual_env ~= nil and virtual_env or os.getenv("VIRTUAL_ENV")
    if env_dir and python_bin_in_venv(env_dir, check_exec) then
        return env_dir:gsub("/+$", "")
    end

    local search_root = (start_dir and start_dir ~= "") and start_dir or vim.fn.getcwd()
    local shared_venv = find_shared_venv(search_root, venvs_root or default_venvs_root(), check_exec)
    if shared_venv then
        return shared_venv
    end

    local matches = vim.fs.find(".venv", { path = search_root, upward = true, type = "directory" })
    if matches[1] and python_bin_in_venv(matches[1], check_exec) then
        return matches[1]
    end
    return nil
end

---Resolve the Python interpreter path for the active, shared (`~/.venvs`), or nearest `.venv`.
---Example: `local py = require("deodato.utils.python_venv").resolve_python_bin(config.root_dir)`
---@param start_dir? string
---@param virtual_env? string|nil
---@param is_executable? fun(path: string): boolean
---@param venvs_root? string|nil
---@return string|nil
function M.resolve_python_bin(start_dir, virtual_env, is_executable, venvs_root)
    local check_exec = is_executable or default_is_executable
    local venv_dir = M.find_venv_dir(start_dir, virtual_env, check_exec, venvs_root)
    if not venv_dir then
        return nil
    end
    return venv_dir .. "/bin/python"
end

---Format a virtualenv path for display, substituting the parent project name for generic `.venv`/`venv` directories.
---Example: `require("deodato.utils.python_venv").format_venv_label("/work/my-app/.venv") -- "my-app"`
---@param venv_path string
---@return string
function M.format_venv_label(venv_path)
    -- Normalize interpreter paths (e.g. ".../.venv/bin/python") back to the venv root.
    local normalized = venv_path:gsub("/bin/python[%d%.]*$", ""):gsub("/+$", "")
    local leaf = vim.fs.basename(normalized)
    if not GENERIC_VENV_NAMES[leaf] then
        return leaf
    end
    local parent = vim.fs.dirname(normalized)
    local project_name = parent and vim.fs.basename(parent) or ""
    if project_name == "" or project_name == "/" or project_name == "." then
        return leaf
    end
    return project_name
end

---Read the nearest `.python_version` or `.python-version` file upward from `start_dir`.
---Example: `local ver = require("deodato.utils.python_venv").read_python_version(vim.fn.getcwd())`
---@param start_dir? string
---@return string|nil
function M.read_python_version(start_dir)
    local search_root = (start_dir and start_dir ~= "") and start_dir or vim.fn.getcwd()
    for _, marker in ipairs(SHARED_VENV_MARKERS) do
        local matches = vim.fs.find(marker, { path = search_root, upward = true, type = "file" })
        local value = matches[1] and read_first_trimmed_line(matches[1]) or nil
        if value then
            return value
        end
    end
    return nil
end

return M
