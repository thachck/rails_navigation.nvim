local M = {}

M.config = {
  -- extra singular -> plural inflections, e.g. { octopus = "octopi" }
  irregulars = {},
  -- options merged into the snacks picker call (layout, title, keys, ...)
  picker = {},
}

---@param opts? table
function M.setup(opts)
  M.config = vim.tbl_deep_extend("force", M.config, opts or {})
end

--- Detect the Rails entity of the current buffer and open a picker of related files.
function M.navigate()
  if not pcall(require, "snacks") then
    vim.notify("rails_navigation: snacks.nvim is required", vim.log.levels.ERROR)
    return
  end

  if vim.fn.executable("rg") ~= 1 then
    vim.notify("rails_navigation: ripgrep (rg) is required", vim.log.levels.ERROR)
    return
  end

  local file = vim.api.nvim_buf_get_name(0)
  if file == "" then
    vim.notify("rails_navigation: current buffer has no file", vim.log.levels.WARN)
    return
  end
  file = vim.fs.normalize(file)

  local finder = require("rails_navigation.finder")
  local root = finder.rails_root(file)
  if not root then
    vim.notify("rails_navigation: not inside a Rails project", vim.log.levels.WARN)
    return
  end

  local entity = require("rails_navigation.entity").detect(file:sub(#root + 2), M.config.irregulars)
  if not entity then
    vim.notify("rails_navigation: not a recognized Rails file", vim.log.levels.WARN)
    return
  end

  local related = finder.related(entity, root, file)
  if #related == 0 then
    vim.notify("rails_navigation: no related files found", vim.log.levels.INFO)
    return
  end

  require("rails_navigation.picker").show(entity, related, root, M.config.picker)
end

return M
