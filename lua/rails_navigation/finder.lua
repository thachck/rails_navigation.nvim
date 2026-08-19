--- Locates the Rails root and the files related to an entity by searching the
--- filesystem with ripgrep (rather than constructing single hard-coded paths),
--- so namespaced resources like app/controllers/admin/users_controller.rb are
--- found naturally. rg skips hidden files and honors .gitignore in git repos.
--- The searches run concurrently on plenary.nvim coroutines, so `M.related`
--- must be called from inside a plenary async context (`async.run`).
local a = require("plenary.async")

local M = {}

local RG_TIMEOUT_MS = 3000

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

--- async (cmd, opts) -> vim.SystemCompleted. Never throws: vim.system raises
--- synchronously on ENOENT if rg disappears after navigate()'s preflight, and
--- an error raised after an await point would surface as coroutine noise.
local system = a.wrap(function(cmd, opts, callback)
  local ok, err = pcall(vim.system, cmd, opts, callback)
  if not ok then
    callback({ code = -1, stdout = "", stderr = tostring(err) })
  end
end, 3)

--- Escape gitignore-glob metacharacters so entity-derived names match
--- literally — an unescaped leading "!" would negate the glob and match every
--- file. Backslash escapes are Unix-only in rg's glob engine, like the rest
--- of this plugin's path handling.
---@param name string
---@return string
local function escape_glob(name)
  return (name:gsub("[\\!%[%]{}*?]", "\\%0"))
end

---@param dir string absolute directory to search
---@param globs string[] gitignore-style globs (passed as -g)
---@return string[] # sorted absolute paths
---@return string? # error message when the search failed
local function rg_files(dir, globs)
  -- fast path: skip spawning a process for subtrees that don't exist
  local stat = vim.uv.fs_stat(dir)
  if not stat or stat.type ~= "directory" then
    return {}
  end
  local cmd = { "rg", "--files", "--no-config" }
  for _, glob in ipairs(globs) do
    cmd[#cmd + 1] = "-g"
    cmd[#cmd + 1] = glob
  end
  cmd[#cmd + 1] = dir
  local out = system(cmd, { text = true, timeout = RG_TIMEOUT_MS })
  local err
  if out.code ~= 0 and out.code ~= 1 then -- 1 is rg's clean "no matches"; 124 is a timeout kill
    local detail = (out.stderr or ""):match("[^\n]+") or ("exit code " .. out.code)
    err = ("rg failed in %s: %s"):format(dir, detail)
  end
  local found = {}
  for line in vim.gsplit(out.stdout or "", "\n", { trimempty = true }) do
    found[#found + 1] = vim.fs.normalize(line)
  end
  table.sort(found) -- rg's parallel walk emits in nondeterministic order
  return found, err
end

--- Move files under the entity's namespace dir ahead of the rest, keeping the
--- alphabetical order within each partition. Plain prefix comparison, not a
--- pattern and not substring-contains: namespace dirs may hold pattern magic
--- like "-", and "contains" would over-match nested dirs.
---@param files string[] sorted absolute paths, all under `dir`
---@param dir string absolute directory the files were found under
---@param ns string the entity's namespace
---@return string[]
local function rank_namespace(files, dir, ns)
  if ns == "" then
    return files
  end
  local prefix = dir .. "/" .. ns .. "/"
  local in_ns, rest = {}, {}
  for _, file in ipairs(files) do
    if file:sub(1, #prefix) == prefix then
      in_ns[#in_ns + 1] = file
    else
      rest[#rest + 1] = file
    end
  end
  return vim.list_extend(in_ns, rest)
end

---@param root string
---@param subdir string e.g. "app/models"
---@param basenames string[] exact basenames to match (a slash-less glob matches at any depth)
---@return string[] # sorted absolute paths
---@return string? # error message when the search failed
local function find_by_basename(root, subdir, basenames)
  local globs = {}
  for i, basename in ipairs(basenames) do
    globs[i] = escape_glob(basename)
  end
  return rg_files(root .. "/" .. subdir, globs)
end

--- All files whose immediate parent directory is named `plural`, anywhere under
--- app/views — `**/` matches zero or more directories, `*` doesn't cross `/`.
---@param root string
---@param plural string
---@return string[] # sorted absolute paths
---@return string? # error message when the search failed
local function find_views(root, plural)
  return rg_files(root .. "/app/views", { "**/" .. escape_glob(plural) .. "/*" })
end

---@param entity RailsEntity
---@param root string
---@param current_file string absolute path, excluded from the results
---@return RailsRelatedFile[] # already in final picker order (tests, controller, model, views, source)
---@return string? # first error message when a search failed (results may be partial)
function M.related(entity, root, current_file)
  local ns = entity.namespace

  --- find_by_basename with the entity's namespace ranked first
  ---@param subdir string
  ---@param basenames string[]
  local function ranked(subdir, basenames)
    local files, err = find_by_basename(root, subdir, basenames)
    return rank_namespace(files, root .. "/" .. subdir, ns), err
  end

  local function model_files()
    return ranked("app/models", { entity.singular .. ".rb" })
  end
  local function controller_files()
    return ranked("app/controllers", { entity.plural .. "_controller.rb" })
  end
  local function view_files()
    local files, err = find_views(root, entity.plural)
    return rank_namespace(files, root .. "/app/views", ns), err
  end
  local function model_specs()
    return ranked("spec/models", { entity.singular .. "_spec.rb" })
  end
  --- Controller tests live in four places; each list is ranked and searched
  --- concurrently, then concatenated so the subdir precedence (controllers >
  --- requests > system > features) is preserved.
  local function controller_specs()
    local both = { entity.plural .. "_spec.rb", entity.plural .. "_controller_spec.rb" }
    local outputs = a.util.join({
      function()
        return ranked("spec/controllers", { entity.plural .. "_controller_spec.rb" })
      end,
      function()
        return ranked("spec/requests", both)
      end,
      function()
        return ranked("spec/system", both)
      end,
      function()
        return ranked("spec/features", both)
      end,
    })
    local specs, err = {}, nil
    for _, output in ipairs(outputs) do
      vim.list_extend(specs, output[1])
      err = err or output[2]
    end
    return specs, err
  end
  -- Generic app/ <-> spec/ mirroring: the search is scoped to the mirrored
  -- namespace dir (any depth below it), so a spec that lives shallower than
  -- its source is intentionally not matched.
  ---@param base string "app" | "spec"
  ---@return string
  local function mirrored_dir(base)
    return ns == "" and base or (base .. "/" .. ns)
  end
  local function generic_specs()
    return find_by_basename(root, mirrored_dir("spec"), { entity.singular .. "_spec.rb" })
  end
  local function generic_sources()
    return find_by_basename(root, mirrored_dir("app"), { entity.singular .. ".rb" })
  end

  ---@type { [1]: string, [2]: function }[]
  local groups
  if entity.type == "model" then
    groups = { { "spec", model_specs }, { "controller", controller_files }, { "view", view_files } }
  elseif entity.type == "controller" then
    groups = { { "spec", controller_specs }, { "model", model_files }, { "view", view_files } }
  elseif entity.type == "model_spec" then
    groups = { { "model", model_files } }
  elseif entity.type == "controller_spec" or entity.type == "request_spec" then
    groups = { { "controller", controller_files } }
  elseif entity.type == "view" then
    groups = {
      { "spec", controller_specs },
      { "spec", model_specs },
      { "controller", controller_files },
      { "model", model_files },
    }
  elseif entity.type == "view_spec" then
    groups = { { "view", view_files } }
  elseif entity.type == "generic" then
    groups = { { "spec", generic_specs } }
  elseif entity.type == "generic_spec" then
    groups = { { "source", generic_sources } }
  else
    groups = {}
  end

  local outputs = {}
  if #groups > 0 then -- join() on an empty list would block forever
    local thunks = {}
    for i, group in ipairs(groups) do
      thunks[i] = group[2]
    end
    outputs = a.util.join(thunks)
  end

  local current = vim.fs.normalize(current_file)
  local results = {} ---@type RailsRelatedFile[]
  local err
  for i, group in ipairs(groups) do
    local output = outputs[i] or {}
    err = err or output[2]
    for _, file in ipairs(output[1] or {}) do
      if file ~= current then
        results[#results + 1] = { file = file, label = group[1] }
      end
    end
  end
  return results, err
end

return M
