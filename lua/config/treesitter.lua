-- a list of filetypes to install treesitter parsers and queries
local ensure_installed = {
  "cpp",
  "diff",
  "go",
  "javascript",
  "json",
  "lua",
  "markdown",
  "python",
  "sh",
  "toml",
  "typescript",
  "vim",
  "yaml",
  "zsh",
}

local missing_parser_notified = {}

vim.api.nvim_create_autocmd("FileType", {
  pattern = ensure_installed,

  callback = function(args)
    local ft = vim.bo[args.buf].filetype
    local lang = vim.treesitter.language.get_lang(ft)
    if lang == nil then
      return
    end

    -- check if parser is available
    if not vim.treesitter.language.add(lang) then
      local available = vim.g.ts_available or require("nvim-treesitter").get_available()
      if not vim.g.ts_available then
        vim.g.ts_available = available
      end

      if vim.tbl_contains(available, lang) and not missing_parser_notified[lang] then
        missing_parser_notified[lang] = true
        vim.notify(
          string.format("Missing Treesitter parser for %s. Run :TSInstall %s to install it.", lang, lang),
          vim.log.levels.WARN,
          { title = "nvim-treesitter" }
        )
      end
      return
    end

    if vim.treesitter.language.add(lang) then
      -- start treesitter highlighting
      vim.treesitter.start(args.buf, lang)

      -- the following two statements will enable treesitter folding
      -- vim.wo[0][0].foldexpr = "v:lua.vim.treesitter.foldexpr()"
      -- vim.wo[0][0].foldmethod = "expr"

      -- enable treesitter-based indentation
      -- vim.bo.indentexpr = "v:lua.require'nvim-treesitter'.indentexpr()"
    end
  end,
})
