local M = {}

---@param entries string[]
---@param target string
---@return boolean
local function contains_exact_entry(entries, target)
    for _, entry in ipairs(entries) do
        if entry == target then
            return true
        end
    end
    return false
end

---Prepend an entry to a colon-separated environment variable if not already present.
---Example: `local path = require("deodato.utils.env_path").prepend_colon_entry(vim.env.PATH, "/home/u/.local/bin")`
---@param current_value string|nil
---@param entry string
---@return string
function M.prepend_colon_entry(current_value, entry)
    if entry == "" then
        error("Environment path entry must be non-empty, got empty string")
    end
    if not current_value or current_value == "" then
        return entry
    end
    local normalized = entry:gsub("/+$", "")
    local existing = vim.split(current_value, ":", { plain = true })
    if contains_exact_entry(existing, normalized) or contains_exact_entry(existing, entry) then
        return current_value
    end
    return normalized .. ":" .. current_value
end

return M
