-- Neovim должен открывать любой текстовый файл, даже если его формат неизвестен.
-- Известные типы (по имени, расширению или shebang) обрабатывает встроенный
-- filetype.lua: через vim.filetype.match определяем, что тип известен, и ничего не трогаем.
-- Для всего остального ставим filetype=text, чтобы файл открывался как обычный текст,
-- а не оставался без filetype.

local uv = vim.uv or vim.loop
local fallback_group = vim.api.nvim_create_augroup("hyprcfg_text_fallback", { clear = true })

local function is_binary(buf)
  local name = vim.api.nvim_buf_get_name(buf)
  if name == "" or vim.fn.filereadable(name) == 0 then
    return false
  end

  local stat_ok, stat = pcall(uv.fs_stat, name)
  if stat_ok and stat and stat.type ~= "file" then
    return true
  end

  -- Проверяем первые 8 КиБ: NUL-байт означает бинарный файл.
  local open_ok, fd = pcall(uv.fs_open, name, "r", 438) -- 438 = 0666
  if not open_ok or not fd then
    return false
  end
  local data = uv.fs_read(fd, 8192, 0)
  uv.fs_close(fd)
  return data ~= nil and data:find("\0", 1, true) ~= nil
end

vim.api.nvim_create_autocmd({ "BufReadPost", "BufNewFile" }, {
  group = fallback_group,
  callback = function(args)
    if vim.bo[args.buf].buftype ~= "" then
      return
    end

    local name = vim.api.nvim_buf_get_name(args.buf)
    if name ~= "" then
      local known_ok, known_ft = pcall(vim.filetype.match, { buf = args.buf, filename = name })
      if known_ok and known_ft then
        return -- формат известен — не перезаписываем
      end
    end

    if is_binary(args.buf) then
      return
    end

    vim.bo[args.buf].filetype = "text"
  end,
})
