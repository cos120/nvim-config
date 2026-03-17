local fzf_lua = require("fzf-lua")
local fzf_actions = require("fzf-lua").actions

fzf_lua.setup {
  defaults = {
    file_icons = "mini",
  },
  winopts = {
    row = 0.5,
    height = 0.7,
  },
  files = {
    previewer = false,
    git_icons = true,
    -- using .gitignore is usually good, but still we may want to include some files,
    -- you can create a file `.rgignore` to "unignore" those files, e.g., `.env` files.
    -- see also https://github.com/BurntSushi/ripgrep/discussions/2512
    -- and https://www.reddit.com/r/linuxquestions/comments/zycvud/ripgrep_respect_gitignore_but_show_env_files/
    no_ignore = false,
  },
}

local function open_windows_picker()
  local wins = vim.api.nvim_tabpage_list_wins(0)
  local current_win = vim.api.nvim_get_current_win()
  local entries = {}
  local entry_to_win = {}

  for _, win in ipairs(wins) do
    local buf = vim.api.nvim_win_get_buf(win)
    local name = vim.api.nvim_buf_get_name(buf)
    local label = name == "" and "[No Name]" or vim.fn.fnamemodify(name, ":~:.")
    local win_nr = vim.api.nvim_win_get_number(win)
    local marker = win == current_win and "*" or " "
    local entry = string.format("%s win %d  %s", marker, win_nr, label)

    table.insert(entries, entry)
    entry_to_win[entry] = win
  end

  fzf_lua.fzf_exec(entries, {
    prompt = "Windows> ",
    previewer = false,
    actions = {
      ["enter"] = function(selected, _)
        local target = selected[1] and entry_to_win[selected[1]]
        if target and vim.api.nvim_win_is_valid(target) then
          vim.api.nvim_set_current_win(target)
        end
      end,
    },
  })
end

vim.keymap.set("n", "<leader>ff", function()
  fzf_lua.files {
    actions = {
      ["enter"] = fzf_actions.file_tabedit,
    },
  }
end, { desc = "Fuzzy find files in new tab" })
vim.keymap.set("n", "<leader>fg", "<cmd>FzfLua live_grep<cr>", { desc = "Fuzzy grep files" })
vim.keymap.set(
  "n",
  "<leader>fh",
  "<cmd>FzfLua helptags<cr>",
  { desc = "Fuzzy grep tags in help files" }
)
vim.keymap.set("n", "<leader>fl", "<cmd>FzfLua blines<cr>", { desc = "Fuzzy search lines in current buffer" })
vim.keymap.set("n", "<leader>ft", "<cmd>FzfLua btags<cr>", { desc = "Fuzzy search buffer tags" })
vim.keymap.set(
  "n",
  "<leader>fb",
  "<cmd>FzfLua buffers<cr>",
  { desc = "Fuzzy search opened buffers" }
)
vim.keymap.set("n", "<leader>fw", open_windows_picker, { desc = "Fuzzy search windows" })
vim.keymap.set(
  "n",
  "<leader>fr",
  "<cmd>FzfLua oldfiles<cr>",
  { desc = "Fuzzy search opened files history" }
)
