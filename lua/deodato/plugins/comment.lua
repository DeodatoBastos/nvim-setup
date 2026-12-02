---@param ft_module { get: fun(lang: string, ctype?: integer): string|nil, contains: fun(tree: vim.treesitter.LanguageTree, range: integer[]): vim.treesitter.LanguageTree, calculate: fun(ctx: CommentCtx): string|nil }
local function patch_comment_ft_calculate(ft_module)
    -- Neovim 0.12 changed vim.treesitter.get_parser to return nil instead of throwing
    -- when no parser exists; Comment.nvim (e30b7f2) only checks pcall's ok flag.
    ft_module.calculate = function(ctx)
        local ok, parser = pcall(vim.treesitter.get_parser, vim.api.nvim_get_current_buf())
        if not ok or not parser then
            return ft_module.get(vim.bo.filetype, ctx.ctype)
        end
        local lang = ft_module.contains(parser, {
            ctx.range.srow - 1,
            ctx.range.scol,
            ctx.range.erow - 1,
            ctx.range.ecol,
        }):lang()
        return ft_module.get(lang, ctx.ctype) or ft_module.get(vim.bo.filetype, ctx.ctype)
    end
end

return {
    "numToStr/Comment.nvim",
    config = function()
        patch_comment_ft_calculate(require("Comment.ft"))

        require("Comment").setup({
            ignore = "^$", -- empty lines,
            toggler = {
                line = "<leader>/",
                block = "gb",
            },
            opleader = {
                line = "<leader>/",
                block = "gb",
            },
            -- mappings = false,
            mappings = {
                basic = false,
                extra = false,
            },
            padding = true,
            sticky = true,
            ---@diagnostic disable-next-line: assign-type-mismatch
            pre_hook = nil,
            ---@diagnostic disable-next-line: assign-type-mismatch
            post_hook = nil,
            extra = { above = "gcO", below = "gco", eol = "gcA" },
        })

        vim.g.skip_comment_default_keymaps = true

        local api = require("Comment.api")
        local esc = vim.api.nvim_replace_termcodes("<ESC>", true, false, true)
        -- local config = require("Comment.config")

        local wk = require("which-key")
        local mappings = {
            { "<leader>/", api.toggle.linewise.current, desc = "Comment", mode = "n" },
            {
                "<leader>/",
                function()
                    vim.api.nvim_feedkeys(esc, "nx", false)
                    api.toggle.linewise(vim.fn.visualmode())
                end,
                desc = "Comment",
                mode = { "v" },
            },
            { "<C-;>", api.toggle.linewise.current, desc = "Comment", mode = "n" },
            {
                "<C-;>",
                function()
                    vim.api.nvim_feedkeys(esc, "nx", false)
                    api.toggle.linewise(vim.fn.visualmode())
                end,
                desc = "Comment",
                mode = { "v" },
            },
            { "gb", api.toggle.blockwise.current, desc = "Comment block", mode = "n" },
            {
                "gb",
                function()
                    vim.api.nvim_feedkeys(esc, "nx", false)
                    api.toggle.blockwise(vim.fn.visualmode())
                end,
                desc = "Comment block",
                mode = { "v" },
            },
            {
                "gc",
                group = "Comments",
                { "gcO", api.insert.linewise.above, desc = "Comment above", mode = { "n", "v" } },
                { "gco", api.insert.linewise.below, desc = "Comment below", mode = { "n", "v" } },
                { "gcA", api.insert.linewise.eol, desc = "Comment end of line", mode = { "n", "v" } },
            },
        }
        wk.add(mappings)
    end,
}
