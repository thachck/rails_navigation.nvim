local M = {}

M.config = {
  -- extra singular -> plural inflections, e.g. { octopus = "octopi" }
  irregulars = {},
  -- options merged into the snacks picker call (layout, title, keys, ...)
  picker = {},
}

---@param opts? table
function M.setup(opts)
  opts = opts or {}
  for key in pairs(opts) do
    if M.config[key] == nil then
      vim.notify(("rails_navigation: unknown setup option %q"):format(key), vim.log.levels.WARN)
    end
  end
  M.config = vim.tbl_deep_extend("force", M.config, opts)
end

--- Detect the Rails entity of the current buffer and open a picker of related files.
function M.navigate()
  if not pcall(require, "snacks") then
    vim.notify("rails_navigation: snacks.nvim is required", vim.log.levels.ERROR)
    return
  end

  local ok, a = pcall(require, "plenary.async")
  if not ok then
    vim.notify("rails_navigation: plenary.nvim is required", vim.log.levels.ERROR)
    return
  end

  if vim.fn.executable("rg") ~= 1 then
    vim.notify("rails_navigation: ripgrep (rg) is required", vim.log.levels.ERROR)
    return
  end

  if vim.bo.buftype ~= "" then
    vim.notify("rails_navigation: current buffer is not a file", vim.log.levels.WARN)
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

  local relpath = require("rails_navigation.util").relpath(root, file)
  local entity = require("rails_navigation.entity").detect(relpath, M.config.irregulars)
  if not entity then
    vim.notify("rails_navigation: not a recognized Rails file", vim.log.levels.WARN)
    return
  end

  a.run(function()
    local related, err = finder.related(entity, root, file)
    a.util.scheduler() -- back on the main loop before any API calls
    if err then
      vim.notify("rails_navigation: " .. err, vim.log.levels.WARN)
    end
    if #related == 0 then
      if not err then
        vim.notify("rails_navigation: no related files found", vim.log.levels.INFO)
      end
      return
    end
    require("rails_navigation.picker").show(entity, related, root, M.config.picker)
  end)
end

return M
