local M = {}

---@param root string absolute path of an ancestor directory, no trailing slash
---@param file string absolute path under `root`
---@return string # `file` relative to `root`
function M.relpath(root, file)
  return file:sub(#root + 2)
end

return M
