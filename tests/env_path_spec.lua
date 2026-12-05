local env_path = require("deodato.utils.env_path")

---@param actual string|boolean|nil
---@param expected string|boolean|nil
---@param label string
local function assert_eq(actual, expected, label)
    if actual ~= expected then
        error(string.format("%s: expected %s, got %s", label, vim.inspect(expected), vim.inspect(actual)))
    end
end

local function test_prepends_missing_local_bin()
    local result = env_path.prepend_colon_entry("/usr/local/bin:/usr/bin", "/home/deodato/.local/bin")
    assert_eq(result, "/home/deodato/.local/bin:/usr/local/bin:/usr/bin", "prepends ~/.local/bin when absent")
end

local function test_skips_duplicate_entry()
    local existing = "/usr/bin:/home/deodato/.local/bin:/bin"
    local result = env_path.prepend_colon_entry(existing, "/home/deodato/.local/bin")
    assert_eq(result, existing, "does not duplicate existing entry")
end

local function test_does_not_confuse_prefix_match_with_exact_entry()
    local existing = "/home/deodato/.local/bin2:/usr/bin"
    local result = env_path.prepend_colon_entry(existing, "/home/deodato/.local/bin")
    assert_eq(result, "/home/deodato/.local/bin:/home/deodato/.local/bin2:/usr/bin", "matches exact path segment")
end

local function test_handles_nil_or_empty_current_value()
    assert_eq(env_path.prepend_colon_entry(nil, "/home/deodato/perl5"), "/home/deodato/perl5", "handles nil")
    assert_eq(env_path.prepend_colon_entry("", "/home/deodato/perl5"), "/home/deodato/perl5", "handles empty string")
end

local function test_rejects_empty_entry()
    local ok, err = pcall(env_path.prepend_colon_entry, "/usr/bin", "")
    assert_eq(ok, false, "rejects empty entry")
    assert_eq(tostring(err):find("non-empty", 1, true) ~= nil, true, "error explains expected shape")
end

local tests = {
    test_prepends_missing_local_bin,
    test_skips_duplicate_entry,
    test_does_not_confuse_prefix_match_with_exact_entry,
    test_handles_nil_or_empty_current_value,
    test_rejects_empty_entry,
}

for _, fn in ipairs(tests) do
    fn()
end
print(string.format("OK: %d env_path tests passed", #tests))
