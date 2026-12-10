return {
    "catgoose/nvim-colorizer.lua",
    event = { "BufReadPre", "BufEnter" },
    opts = {
        options = {
            parsers = {
                css = true, -- Enable all CSS formats (names, hex, rgb, hsl, oklch, css_var)
                css_fn = true, -- Enable all CSS color functions
                hex = {
                    rgb = true, -- #RGB hex codes
                    rrggbb = true, -- #RRGGBB hex codes
                    rrggbbaa = true, -- #RRGGBBAA hex codes
                },
                names = { enable = true }, -- "Name" codes like Blue
                rgb = { enable = true }, -- CSS rgb() and rgba() functions
                hsl = { enable = true }, -- CSS hsl() and hsla() functions
            },
        },
    },
}
