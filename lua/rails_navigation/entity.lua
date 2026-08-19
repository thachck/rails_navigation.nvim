--- Detects which Rails entity a file is, from its path relative to the Rails root.
local inflector = require("rails_navigation.inflector")

local M = {}

---@class RailsEntity
---@field type "model"|"controller"|"view"|"model_spec"|"controller_spec"|"request_spec"|"view_spec"|"generic"|"generic_spec"
---@field singular string e.g. "user"
---@field plural string e.g. "users"
---@field namespace string "" | "admin" | "admin/billing"

---@param rest string path after the known prefix, e.g. "admin/user.rb"
---@return string namespace, string basename
local function split_dir(rest)
  local ns, base = rest:match("^(.*)/([^/]+)$")
  if ns then
    return ns, base
  end
  return "", rest
end

---@param singular string
---@param irregulars? table<string, string>
---@return string singular, string plural
local function from_singular(singular, irregulars)
  return singular, inflector.pluralize(singular, irregulars)
end

---@param plural string
---@param irregulars? table<string, string>
---@return string singular, string plural
local function from_plural(plural, irregulars)
  return inflector.singularize(plural, irregulars), plural
end

---@param type string
---@param singular string
---@param plural string
---@param namespace string
---@return RailsEntity
local function entity(type, singular, plural, namespace)
  return { type = type, singular = singular, plural = plural, namespace = namespace }
end

--- Parse a view-like path ("admin/users/index.html.erb") into namespace + resource dir.
--- The resource dir is the file's immediate parent; a file with no parent dir is not a view.
---@param rest string
---@return string? namespace, string? plural
local function parse_view(rest)
  local dirpart = rest:match("^(.+)/[^/]+$")
  if not dirpart then
    return nil
  end
  return split_dir(dirpart)
end

---@param relpath string path relative to the Rails root, "/"-separated
---@param irregulars? table<string, string> user-supplied singular -> plural overrides
---@return RailsEntity?
function M.detect(relpath, irregulars)
  local rest = relpath:match("^app/models/(.+%.rb)$")
  if rest then
    local ns, base = split_dir(rest)
    local name = base:match("^(.+)%.rb$")
    return entity("model", name, inflector.pluralize(name, irregulars), ns)
  end

  rest = relpath:match("^app/controllers/(.+)$")
  if rest then
    local ns, base = split_dir(rest)
    local name = base:match("^(.+)_controller%.rb$")
    if name then
      local singular, plural = from_plural(name, irregulars)
      return entity("controller", singular, plural, ns)
    end
  end

  rest = relpath:match("^app/views/(.+)$")
  if rest then
    local ns, plural = parse_view(rest)
    if plural then
      local singular = inflector.singularize(plural, irregulars)
      return entity("view", singular, plural, ns)
    end
  end

  rest = relpath:match("^spec/models/(.+)$")
  if rest then
    local ns, base = split_dir(rest)
    local name = base:match("^(.+)_spec%.rb$")
    if name then
      local singular, plural = from_singular(name, irregulars)
      return entity("model_spec", singular, plural, ns)
    end
  end

  rest = relpath:match("^spec/controllers/(.+)$")
  if rest then
    local ns, base = split_dir(rest)
    local name = base:match("^(.+)_controller_spec%.rb$")
    if name then
      local singular, plural = from_plural(name, irregulars)
      return entity("controller_spec", singular, plural, ns)
    end
  end

  rest = relpath:match("^spec/requests/(.+)$")
  if rest then
    local ns, base = split_dir(rest)
    -- try the _controller_spec suffix first so "users_controller_spec.rb"
    -- parses as resource "users", not "users_controller"
    local name = base:match("^(.+)_controller_spec%.rb$") or base:match("^(.+)_spec%.rb$")
    if name then
      local singular, plural = from_plural(name, irregulars)
      return entity("request_spec", singular, plural, ns)
    end
  end

  rest = relpath:match("^spec/views/(.+)$")
  if rest then
    local ns, plural = parse_view(rest)
    if plural then
      local singular = inflector.singularize(plural, irregulars)
      return entity("view_spec", singular, plural, ns)
    end
  end

  -- Fallback: generic app/ <-> spec/ path mirroring (app/abc/xyz.rb <->
  -- spec/abc/xyz_spec.rb). Branches above that match a prefix but not the
  -- expected filename fall through to here. No inflection: singular and
  -- plural are both the raw name; namespace is the dir under app/ or spec/.
  rest = relpath:match("^app/(.+)%.rb$")
  if rest then
    local ns, name = split_dir(rest)
    return entity("generic", name, name, ns)
  end

  rest = relpath:match("^spec/(.+)_spec%.rb$")
  if rest then
    local ns, name = split_dir(rest)
    return entity("generic_spec", name, name, ns)
  end

  return nil
end

return M
