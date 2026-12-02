return {
    "linux-cultist/venv-selector.nvim",
    dependencies = {
        "neovim/nvim-lspconfig",
        "nvim-telescope/telescope.nvim",
        -- "mfussenegger/nvim-dap",
        -- "mfussenegger/nvim-dap-python", -- Optional if you use DAP
    },
    ft = "python",
    opts = {
        search = {
            venvs = {
                command = "$FD '/bin/python$' ~/.venvs --no-ignore-vcs --full-path --color never",
            },
        },
        options = {
            -- Prevent venv-selector from overwriting noice.nvim's vim.notify on ft=python load.
            override_notify = false,
            notify_user_on_venv_activation = true,
            statusline_func = {
                lualine = function() -- called by lualine
                    local venv_path = require("venv-selector").venv()
                    local icon = require("nvim-web-devicons")
                    local py_icon, _ = icon.get_icon(".py")

                    if not venv_path or venv_path == "" then
                        return "1"
                    end

                    local venv_name = require("deodato.utils.python_venv").format_venv_label(venv_path)
                    if not venv_name or venv_name == "" then
                        return "2"
                    end

                    return " " .. py_icon .. " " .. venv_name .. " "
                end,
            },
        },
    },
    keys = {
        { "<leader>V", "<cmd>VenvSelect<cr>" },
    },
}
