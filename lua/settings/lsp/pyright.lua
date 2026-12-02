return {
    -- root_dir = require("utils").get_python_root,
    root_markers = {
        ".python_version",
        ".python-version",
        ".venv",
        "pyproject.toml",
        "pyrightconfig.json",
        "setup.py",
        "setup.cfg",
        "requirements.txt",
        "Pipfile",
        ".git",
    },
    before_init = function(_, config)
        local python_bin = require("deodato.utils.python_venv").resolve_python_bin(config.root_dir)
        if not python_bin then
            return
        end
        config.settings = config.settings or {}
        config.settings.python = config.settings.python or {}
        config.settings.python.pythonPath = python_bin
    end,
    settings = {
        pyright = {
            analysis = {
                typeCheckingMode = "basic",
                autoImportCompletions = true,
                diagnosticMode = "openFilesOnly", -- workspace
            },
            disableOrganizeImports = false,
            inlayHints = {
                variableTypes = true,
                functionReturnTypes = true,
            },
            include = {
                "src",
            },
            reportMissingImports = true,
        },
        python = {
            analysis = {
                typeCheckingMode = "basic",
                autoImportCompletions = true,
                diagnosticMode = "openFilesOnly", -- workspace
            },
            disableOrganizeImports = false,
            inlayHints = {
                variableTypes = true,
                functionReturnTypes = true,
            },
            include = {
                "src",
            },
            reportMissingImports = true,
        },
    },
}
