return {
    cmd = {
        "clangd",
        "--background-index",
        "--clang-tidy",
        "--all-scopes-completion",
        "--completion-style=detailed",
        "--pch-storage=memory",
        "--enable-config",
        "--fallback-style=WebKit",
        "--log=error",
    },
    -- Omit compound `c.doxygen` / `cpp.doxygen` filetypes flagged as unknown by Nvim 0.13 checkhealth.
    filetypes = { "c", "cpp", "objc", "objcpp", "cuda" },
}
