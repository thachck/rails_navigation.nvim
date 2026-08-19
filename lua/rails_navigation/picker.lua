--- snacks.nvim picker integration.
local util = require("rails_navigation.util")

local M = {}

--- Items are pre-sorted (tests, controller, model, views, source); snacks preserves
--- insertion order on an empty prompt (sort_empty = false, sort by score then idx).
--- The built-in "file" format renders item.label (SnacksPickerLabel) before the path.
---@param related RailsRelatedFile[]
---@param root string
---@return table[] # snacks.picker.finder.Item[]
function M.build_items(related, root)
  local width = 0
  for _, r in ipairs(related) do
    width = math.max(width, #r.label)
  end
  local items = {}
  for _, r in ipairs(related) do
    items[#items + 1] = {
      -- the label word comes first so typing "spec"/"view"/"model" in the
      -- prompt filters the list by kind — intentional, keep it
      text = r.label .. " " .. util.relpath(root, r.file),
      file = r.file,
      label = ("%-" .. width .. "s"):format(r.label),
    }
  end
  return items
end

---@param entity RailsEntity
---@param related RailsRelatedFile[]
---@param root string
---@param user_opts? table merged into the snacks picker options
function M.show(entity, related, root, user_opts)
  local resource = entity.namespace ~= "" and (entity.namespace .. "/" .. entity.plural) or entity.plural
  require("snacks").picker.pick(vim.tbl_deep_extend("force", {
    title = "Rails: " .. resource,
    items = M.build_items(related, root),
    format = "file",
    preview = "file",
    cwd = root,
  }, user_opts or {}))
end

return M
