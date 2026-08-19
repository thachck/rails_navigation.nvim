--- Locates the Rails root and the files related to an entity by searching the
--- filesystem with ripgrep (rather than constructing single hard-coded paths),
--- so namespaced resources like app/controllers/admin/users_controller.rb are
--- found naturally. rg skips hidden files and honors .gitignore in git repos.
local M = {}

---@class RailsRelatedFile
---@field file string absolute path
---@field label "spec"|"controller"|"model"|"view"|"source"

---@param file string absolute path of the current file
---@return string? # absolute path of the Rails root, or nil
function M.rails_root(file)
  return vim.fs.root(file, function(name, path)
    return name == "config" and vim.uv.fs_stat(path .. "/config/application.rb") ~= nil
  end)
end

--- Entity names are snake_case (Rails autoloading), so they are used in globs
--- verbatim — glob metacharacters in names are not escaped.
---@param dir string absolute directory to search
---@param globs string[] gitignore-style globs (passed as -g)
---@return string[] # sorted absolute paths
local function rg_files(dir, globs)
  -- fast path: skip spawning a process for subtrees that don't exist
  if not vim.uv.fs_stat(dir) then
    return {}
  end
  local cmd = { "rg", "--files", "--no-config", "--no-messages" }
  for _, glob in ipairs(globs) do
    cmd[#cmd + 1] = "-g"
    cmd[#cmd + 1] = glob
  end
  cmd[#cmd + 1] = dir
  local out = vim.system(cmd, { text = true }):wait()
  local found = {}
  for line in vim.gsplit(out.stdout or "", "\n", { trimempty = true }) do
    found[#found + 1] = line
  end
  table.sort(found) -- rg's parallel walk emits in nondeterministic order
  return found
end

---@param root string
---@param subdir string e.g. "app/models"
---@param basenames string[] exact basenames to match (a slash-less glob matches at any depth)
---@return string[] # sorted absolute paths
local function find_by_basename(root, subdir, basenames)
  return rg_files(root .. "/" .. subdir, basenames)
end

--- All files whose immediate parent directory is named `plural`, anywhere under
--- app/views — `**/` matches zero or more directories, `*` doesn't cross `/`.
---@param root string
---@param plural string
---@return string[] # sorted absolute paths
local function find_views(root, plural)
  return rg_files(root .. "/app/views", { "**/" .. plural .. "/*" })
end

---@param entity RailsEntity
---@param root string
---@param current_file string absolute path, excluded from the results
---@return RailsRelatedFile[] # already in final picker order (tests, controller, model, views, source)
function M.related(entity, root, current_file)
  local function model_files()
    return find_by_basename(root, "app/models", { entity.singular .. ".rb" })
  end
  local function controller_files()
    return find_by_basename(root, "app/controllers", { entity.plural .. "_controller.rb" })
  end
  local function view_files()
    return find_views(root, entity.plural)
  end
  local function model_specs()
    return find_by_basename(root, "spec/models", { entity.singular .. "_spec.rb" })
  end
  local function controller_specs()
    local specs = find_by_basename(root, "spec/controllers", { entity.plural .. "_controller_spec.rb" })
    return vim.list_extend(
      specs,
      find_by_basename(root, "spec/requests", {
        entity.plural .. "_spec.rb",
        entity.plural .. "_controller_spec.rb",
      })
    )
  end
  -- Generic app/ <-> spec/ mirroring: the search is scoped to the mirrored
  -- namespace dir (any depth below it), so a spec that lives shallower than
  -- its source is intentionally not matched.
  ---@param base string "app" | "spec"
  ---@return string
  local function mirrored_dir(base)
    return entity.namespace == "" and base or (base .. "/" .. entity.namespace)
  end
  local function generic_specs()
    return find_by_basename(root, mirrored_dir("spec"), { entity.singular .. "_spec.rb" })
  end
  local function generic_sources()
    return find_by_basename(root, mirrored_dir("app"), { entity.singular .. ".rb" })
  end

  ---@type { [1]: string, [2]: string[] }[]
  local groups
  if entity.type == "model" then
    groups = { { "spec", model_specs() }, { "controller", controller_files() }, { "view", view_files() } }
  elseif entity.type == "controller" then
    groups = { { "spec", controller_specs() }, { "model", model_files() }, { "view", view_files() } }
  elseif entity.type == "model_spec" then
    groups = { { "model", model_files() } }
  elseif entity.type == "controller_spec" or entity.type == "request_spec" then
    groups = { { "controller", controller_files() } }
  elseif entity.type == "view" then
    groups = {
      { "spec", controller_specs() },
      { "spec", model_specs() },
      { "controller", controller_files() },
      { "model", model_files() },
    }
  elseif entity.type == "view_spec" then
    groups = { { "view", view_files() } }
  elseif entity.type == "generic" then
    groups = { { "spec", generic_specs() } }
  elseif entity.type == "generic_spec" then
    groups = { { "source", generic_sources() } }
  else
    groups = {}
  end

  local current = vim.fs.normalize(current_file)
  local results = {} ---@type RailsRelatedFile[]
  for _, group in ipairs(groups) do
    for _, file in ipairs(group[2]) do
      if file ~= current then
        results[#results + 1] = { file = file, label = group[1] }
      end
    end
  end
  return results
end

return M
