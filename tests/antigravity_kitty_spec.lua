local agy_kitty = require("deodato.utils.antigravity_kitty")

---@class FakeKittyRunner
---@field calls { argv: string[], stdin: string|nil }[]
---@field notifications { msg: string, level: integer }[]
---@field env table<string, string>
---@field executables table<string, boolean>
---@field cwd string
---@field context { path: string, start_line: integer|nil, end_line: integer|nil }
---@field ls_windows table
---@field launch_output string
local FakeKittyRunner = {}
FakeKittyRunner.__index = FakeKittyRunner

---@return FakeKittyRunner
function FakeKittyRunner.new()
    return setmetatable({
        calls = {},
        notifications = {},
        env = {
            KITTY_WINDOW_ID = "1",
            KITTY_LISTEN_ON = "unix:/tmp/mykitty-test",
        },
        executables = {
            kitty = true,
            agy = true,
        },
        cwd = "/home/deodato/project",
        context = { path = "/home/deodato/project/src/main.lua", start_line = nil, end_line = nil },
        ls_windows = { { tabs = { { windows = { { id = 1, user_vars = {} } } } } } },
        launch_output = "42\n",
    }, FakeKittyRunner)
end

---@return KittyDeps
function FakeKittyRunner:deps()
    return {
        run = function(argv, stdin)
            table.insert(self.calls, { argv = argv, stdin = stdin })
            local cmd = argv[5]
            if cmd == "ls" then
                return { code = 0, stdout = vim.json.encode(self.ls_windows), stderr = "" }
            end
            if cmd == "launch" then
                return { code = 0, stdout = self.launch_output, stderr = "" }
            end
            return { code = 0, stdout = "", stderr = "" }
        end,
        getenv = function(name)
            return self.env[name]
        end,
        is_executable = function(bin)
            return self.executables[bin] == true
        end,
        getcwd = function()
            return self.cwd
        end,
        notify = function(msg, level)
            table.insert(self.notifications, { msg = msg, level = level })
        end,
        get_context = function()
            return self.context
        end,
    }
end

local function assert_eq(actual, expected, label)
    if actual ~= expected then
        error(string.format("%s: expected %s, got %s", label, vim.inspect(expected), vim.inspect(actual)))
    end
end

local function test_launches_vsplit_when_none_open()
    local fake = FakeKittyRunner.new()
    local id = agy_kitty.open_vsplit(fake:deps())
    assert_eq(id, 42, "launched window id")
    assert_eq(#fake.calls, 2, "ls then launch")
    assert_eq(fake.calls[2].argv[5], "launch", "second command is launch")
    assert_eq(vim.tbl_contains(fake.calls[2].argv, "--location=vsplit"), true, "uses vsplit location")
    assert_eq(vim.tbl_contains(fake.calls[2].argv, "--var=antigravity=true"), true, "marks antigravity user var")
    assert_eq(vim.tbl_contains(fake.calls[2].argv, "--cwd=/home/deodato/project"), true, "uses nvim cwd")
end

local function test_focuses_existing_split_instead_of_relaunching()
    local fake = FakeKittyRunner.new()
    fake.ls_windows = {
        { tabs = { { windows = { { id = 1, user_vars = {} }, { id = 9, user_vars = { antigravity = "true" } } } } } },
    }
    local id = agy_kitty.open_hsplit(fake:deps())
    assert_eq(id, 9, "reuses existing window id")
    assert_eq(#fake.calls, 2, "ls then focus-window")
    assert_eq(fake.calls[2].argv[5], "focus-window", "focuses existing window")
    assert_eq(fake.calls[2].argv[6], "--match=id:9", "matches exact window id")
end

local function test_warns_when_outside_kitty()
    local fake = FakeKittyRunner.new()
    fake.env.KITTY_WINDOW_ID = nil
    local id = agy_kitty.open_or_focus("vsplit", fake:deps())
    assert_eq(id, nil, "returns nil outside kitty")
    assert_eq(#fake.calls, 0, "does not invoke kitty")
    assert_eq(#fake.notifications, 1, "notifies user")
end

local function test_rejects_invalid_split_location()
    local fake = FakeKittyRunner.new()
    local ok, err = pcall(agy_kitty.open_or_focus, "diagonal", fake:deps())
    assert_eq(ok, false, "invalid location throws")
    assert_eq(tostring(err):find("diagonal", 1, true) ~= nil, true, "error includes offending value")
end

local function test_closes_existing_split()
    local fake = FakeKittyRunner.new()
    fake.ls_windows = {
        { tabs = { { windows = { { id = 7, user_vars = { antigravity = "true" } } } } } },
    }
    local closed = agy_kitty.close_split(fake:deps())
    assert_eq(closed, true, "closes existing split")
    assert_eq(fake.calls[2].argv[5], "close-window", "runs close-window")
    assert_eq(fake.calls[2].argv[6], "--match=id:7", "closes matching window")
end

local function test_formats_and_sends_visual_context()
    local fake = FakeKittyRunner.new()
    fake.ls_windows = {
        { tabs = { { windows = { { id = 12, user_vars = { antigravity = "true" } } } } } },
    }
    fake.context = { path = "/home/deodato/project/src/main.lua", start_line = 10, end_line = 25 }
    local sent = agy_kitty.send_context(fake:deps())
    assert_eq(sent, true, "sends context when split open")
    assert_eq(fake.calls[2].argv[5], "send-text", "runs send-text")
    assert_eq(fake.calls[2].stdin, "@src/main.lua:10-25 ", "formats relative path and line range")
    assert_eq(fake.calls[3].argv[5], "focus-window", "focuses antigravity split after sending")
end

local function test_format_context_reference_normal_and_empty()
    assert_eq(
        agy_kitty.format_context_reference("/home/deodato/project/a.lua", "/home/deodato/project", nil, nil),
        "@a.lua ",
        "relative file without range"
    )
    assert_eq(agy_kitty.format_context_reference("", "/home/deodato/project", nil, nil), nil, "empty buffer path")
end

local tests = {
    test_launches_vsplit_when_none_open,
    test_focuses_existing_split_instead_of_relaunching,
    test_warns_when_outside_kitty,
    test_rejects_invalid_split_location,
    test_closes_existing_split,
    test_formats_and_sends_visual_context,
    test_format_context_reference_normal_and_empty,
}

for _, fn in ipairs(tests) do
    fn()
end
print(string.format("OK: %d antigravity_kitty tests passed", #tests))
