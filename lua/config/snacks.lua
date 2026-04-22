local doge_file = vim.fn.stdpath("config") .. "/resources/doge"
local dashboard_width = 83
local strchars = vim.fn.strchars
local strcharpart = vim.fn.strcharpart
local strdisplaywidth = vim.fn.strdisplaywidth

local empty_dashboard_text = { { "" } }
local ansi_csi_pattern = "\27%[([%d;?]*)([A-Za-z])"
local ansi_param_pattern = "[^;]+"
local sgr_final_byte = "m"

local sgr = {
  reset = 0,
  foreground_default = 39,
  background_default = 49,
  foreground_rgb = 38,
  background_rgb = 48,
  truecolor_mode = 2,
}

local sgr_rgb = {
  mode_offset = 1,
  red_offset = 2,
  green_offset = 3,
  blue_offset = 4,
  skip = 4,
}

local doge_highlights = {
  count = 0,
  names = {},
  specs = {},
}

local function rgb(red, green, blue)
  return string.format("#%02x%02x%02x", red, green, blue)
end

local function set_doge_highlights()
  for name, spec in pairs(doge_highlights.specs) do
    vim.api.nvim_set_hl(0, name, spec)
  end
end

local function doge_highlight(fg, bg)
  if not fg and not bg then
    return nil
  end

  local key = (fg or "") .. "|" .. (bg or "")
  if doge_highlights.names[key] then
    return doge_highlights.names[key]
  end

  doge_highlights.count = doge_highlights.count + 1
  local name = "DogeDashboard" .. doge_highlights.count
  local spec = { fg = fg, bg = bg }

  doge_highlights.names[key] = name
  doge_highlights.specs[name] = spec
  vim.api.nvim_set_hl(0, name, spec)

  return name
end

local function parse_sgr_codes(params)
  local codes = {}
  for part in (params ~= "" and params or tostring(sgr.reset)):gmatch(ansi_param_pattern) do
    local code = tonumber(part)
    if code then
      table.insert(codes, code)
    end
  end

  return #codes > 0 and codes or { sgr.reset }
end

local function read_rgb(codes, index)
  return codes[index + sgr_rgb.red_offset],
    codes[index + sgr_rgb.green_offset],
    codes[index + sgr_rgb.blue_offset]
end

local function apply_sgr(params, state)
  local codes = parse_sgr_codes(params)
  local index = 1

  while index <= #codes do
    local code = codes[index]
    if code == sgr.reset then
      state.fg = nil
      state.bg = nil
    elseif code == sgr.foreground_default then
      state.fg = nil
    elseif code == sgr.background_default then
      state.bg = nil
    elseif
      (code == sgr.foreground_rgb or code == sgr.background_rgb)
      and codes[index + sgr_rgb.mode_offset] == sgr.truecolor_mode
    then
      local red, green, blue = read_rgb(codes, index)
      if red and green and blue then
        if code == sgr.foreground_rgb then
          state.fg = rgb(red, green, blue)
        else
          state.bg = rgb(red, green, blue)
        end
        index = index + sgr_rgb.skip
      end
    end

    index = index + 1
  end
end

local function strip_ansi(line)
  return line:gsub(ansi_csi_pattern, "")
end

local function visible_width(line)
  return strdisplaywidth(strip_ansi(line))
end

local function trim_empty_tail(lines, widths)
  while #lines > 0 and widths[#widths] == 0 do
    table.remove(lines)
    table.remove(widths)
  end
end

local function append_visible_line(texts, line, crop_start)
  local state = {}
  local source_column = 0
  local rendered_width = 0
  local current_hl = false
  local chunk = {}

  local function flush()
    if #chunk == 0 then
      return
    end

    local text = table.concat(chunk)
    if current_hl then
      table.insert(texts, { text, hl = current_hl })
    else
      table.insert(texts, { text })
    end
    chunk = {}
  end

  local function push_char(char)
    local char_width = math.max(strdisplaywidth(char), 0)
    local next_source_column = source_column + char_width
    local fully_inside_crop = source_column >= crop_start
    local fits_dashboard = rendered_width + char_width <= dashboard_width

    if fully_inside_crop and fits_dashboard then
      local hl = doge_highlight(state.fg, state.bg) or false
      if hl ~= current_hl then
        flush()
        current_hl = hl
      end
      table.insert(chunk, char)
      rendered_width = rendered_width + char_width
    end

    source_column = next_source_column
    return rendered_width >= dashboard_width
  end

  local function push_text(text)
    for index = 0, strchars(text) - 1 do
      if push_char(strcharpart(text, index, 1)) then
        return true
      end
    end

    return false
  end

  local position = 1
  while position <= #line and rendered_width < dashboard_width do
    local escape_start, escape_end, params, final = line:find(ansi_csi_pattern, position)
    if not escape_start then
      push_text(line:sub(position))
      break
    end

    if escape_start > position and push_text(line:sub(position, escape_start - 1)) then
      break
    end

    if final == sgr_final_byte and not params:find("?", 1, true) then
      apply_sgr(params, state)
    end

    position = escape_end + 1
  end

  flush()
end

local function doge_crop_start(widths)
  local max_width = 0
  for _, width in ipairs(widths) do
    max_width = math.max(max_width, width)
  end

  return math.max(math.floor((max_width - dashboard_width) / 2), 0)
end

local function doge_text()
  local ok, lines = pcall(vim.fn.readfile, doge_file)
  if not ok then
    return empty_dashboard_text
  end

  local widths = vim.tbl_map(visible_width, lines)
  trim_empty_tail(lines, widths)

  local crop_start = doge_crop_start(widths)
  local texts = {}
  for index, line in ipairs(lines) do
    append_visible_line(texts, line, crop_start)
    if index < #lines then
      table.insert(texts, { "\n" })
    end
  end

  set_doge_highlights()
  return #texts > 0 and texts or empty_dashboard_text
end

vim.api.nvim_create_autocmd("FileType", {
  pattern = "snacks_dashboard",
  group = vim.api.nvim_create_augroup("snacks_dashboard_keymaps", { clear = true }),
  callback = function(event)
    vim.keymap.set("n", ".", "<Nop>", {
      buffer = event.buf,
      silent = true,
      desc = "Disable repeat edit on dashboard",
    })
  end,
})

vim.api.nvim_create_autocmd("ColorScheme", {
  group = vim.api.nvim_create_augroup("doge_dashboard_highlights", { clear = true }),
  callback = set_doge_highlights,
})

require("snacks").setup {
  -- more beautiful vim.ui.input
  input = {
    enabled = true,
    win = {
      relative = "cursor",
      backdrop = true,
    },
  },
  -- more beautiful vim.ui.select
  picker = { enabled = true },
  -- startup dashboard
  dashboard = {
    enabled = true,
    width = dashboard_width,
    sections = {
      { text = doge_text(), align = "center", padding = 1 },
      { section = "keys", gap = 1, padding = 1 },
      { section = "startup" },
    },
  },
}
