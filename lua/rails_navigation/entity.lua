--- Detects which Rails entity a file is, from its path relative to the Rails root.
local inflector = require("rails_navigation.inflector")

local M = {}

---@alias RailsEntityType "model"|"controller"|"view"|"model_spec"|"controller_spec"|"request_spec"|"view_spec"|"generic"|"generic_spec"

---@class RailsEntity
---@field type RailsEntityType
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

---@param type RailsEntityType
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

--- Concern dirs hold modules, not resources — skip them so the file falls
--- through to the generic fallback (namespace "models/concerns"), matching
--- how app/controllers/concerns already behaves via its suffix mismatch.
---@param ns string
---@return boolean
local function not_concerns(ns)
  return ns ~= "concerns" and not ns:match("^concerns/")
end

--- Ordered detection rules, tried top to bottom. A rule whose `prefix`
--- matches but whose filename check fails falls through to later rules —
--- that routing is what sends app/controllers/concerns/*.rb and other
--- unmatched names to the trailing generic fallbacks.
---
--- Rule shapes:
--- - `suffix` (captures the resource name) + `inflect`: regular entities;
---   optional `guard` on the namespace
--- - `parse` (+ optional `suffix` as a plain filename guard): view-like
---   paths, where the resource is the file's parent directory
--- - `raw`: generic app/ <-> spec/ path mirroring; no inflection, singular
---   and plural are both the raw name, namespace is the dir under app|spec/
local RULES = {
  {
    prefix = "^app/models/(.+)$",
    type = "model",
    suffix = "^(.+)%.rb$",
    inflect = from_singular,
    guard = not_concerns,
  },
  { prefix = "^app/controllers/(.+)$", type = "controller", suffix = "^(.+)_controller%.rb$", inflect = from_plural },
  { prefix = "^app/views/(.+)$", type = "view", parse = parse_view },
  {
    prefix = "^spec/models/(.+)$",
    type = "model_spec",
    suffix = "^(.+)_spec%.rb$",
    inflect = from_singular,
    guard = not_concerns,
  },
  {
    prefix = "^spec/controllers/(.+)$",
    type = "controller_spec",
    suffix = "^(.+)_controller_spec%.rb$",
    inflect = from_plural,
  },
  -- for request/system/feature specs, the _controller_spec rule comes first
  -- so "users_controller_spec.rb" parses as resource "users", not
  -- "users_controller"
  {
    prefix = "^spec/requests/(.+)$",
    type = "request_spec",
    suffix = "^(.+)_controller_spec%.rb$",
    inflect = from_plural,
  },
  { prefix = "^spec/requests/(.+)$", type = "request_spec", suffix = "^(.+)_spec%.rb$", inflect = from_plural },
  {
    prefix = "^spec/system/(.+)$",
    type = "request_spec",
    suffix = "^(.+)_controller_spec%.rb$",
    inflect = from_plural,
  },
  { prefix = "^spec/system/(.+)$", type = "request_spec", suffix = "^(.+)_spec%.rb$", inflect = from_plural },
  {
    prefix = "^spec/features/(.+)$",
    type = "request_spec",
    suffix = "^(.+)_controller_spec%.rb$",
    inflect = from_plural,
  },
  { prefix = "^spec/features/(.+)$", type = "request_spec", suffix = "^(.+)_spec%.rb$", inflect = from_plural },
  { prefix = "^spec/views/(.+)$", type = "view_spec", parse = parse_view, suffix = "_spec%.rb$" },
  { prefix = "^app/(.+)%.rb$", type = "generic", raw = true },
  { prefix = "^spec/(.+)_spec%.rb$", type = "generic_spec", raw = true },
}

---@param rule table
---@param rest string the rule's prefix capture
---@param irregulars? table<string, string>
---@return RailsEntity?
local function apply(rule, rest, irregulars)
  if rule.parse then
    if rule.suffix and not rest:match("[^/]+$"):match(rule.suffix) then
      return nil
    end
    local ns, plural = rule.parse(rest)
    if not plural then
      return nil
    end
    return entity(rule.type, inflector.singularize(plural, irregulars), plural, ns)
  end

  local ns, base = split_dir(rest)
  if rule.guard and not rule.guard(ns) then
    return nil
  end
  if rule.raw then
    return entity(rule.type, base, base, ns)
  end
  local name = base:match(rule.suffix)
  if not name then
    return nil
  end
  local singular, plural = rule.inflect(name, irregulars)
  return entity(rule.type, singular, plural, ns)
end

---@param relpath string path relative to the Rails root, "/"-separated
---@param irregulars? table<string, string> user-supplied singular -> plural overrides
---@return RailsEntity?
function M.detect(relpath, irregulars)
  for _, rule in ipairs(RULES) do
    local rest = relpath:match(rule.prefix)
    if rest then
      local found = apply(rule, rest, irregulars)
      if found then
        return found
      end
    end
  end
  return nil
end

return M
