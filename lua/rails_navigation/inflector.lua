--- Minimal English inflector for Rails naming conventions.
--- Operates on the last underscore-separated segment (sales_person -> sales_people).
local M = {}

local UNCOUNTABLE = {
  deer = true,
  equipment = true,
  fish = true,
  information = true,
  money = true,
  news = true,
  series = true,
  sheep = true,
  species = true,
  staff = true,
}

--- singular -> plural. Includes words the rules below cannot round-trip:
--- - a generic "[sxz]es" singular rule would break -se words like houses/cases
--- - -ve nouns (curve, wave, …) would be mangled by the -ves rules; that
---   ambiguity with wolf/wolves is inherent to English, so further cases
---   (`cafe` → `caves`) are the user's to fix via the `irregulars` option
--- - -oe nouns (shoe, toe, …) would be clipped by the (o)es rule
--- - basis/analysis/diagnosis follow ActiveSupport, so `bases` singularizes
---   to `basis`; a `Base` model needs `irregulars = { base = "bases" }`
local IRREGULARS = {
  alias = "aliases",
  analysis = "analyses",
  archive = "archives",
  basis = "bases",
  bonus = "bonuses",
  bus = "buses",
  calorie = "calories",
  campus = "campuses",
  canoe = "canoes",
  child = "children",
  cookie = "cookies",
  criterion = "criteria",
  curve = "curves",
  datum = "data",
  diagnosis = "diagnoses",
  doe = "does",
  echo = "echoes",
  foe = "foes",
  foot = "feet",
  goose = "geese",
  groove = "grooves",
  hero = "heroes",
  hive = "hives",
  hoe = "hoes",
  man = "men",
  medium = "media",
  mouse = "mice",
  move = "moves",
  movie = "movies",
  nerve = "nerves",
  oboe = "oboes",
  person = "people",
  potato = "potatoes",
  quiz = "quizzes",
  reserve = "reserves",
  shoe = "shoes",
  sleeve = "sleeves",
  status = "statuses",
  toe = "toes",
  tomato = "tomatoes",
  tooth = "teeth",
  valve = "valves",
  virus = "viruses",
  wave = "waves",
  woman = "women",
  zombie = "zombies",
}

local PLURAL_RULES = {
  { "([sxz])$", "%1es" },
  { "([cs]h)$", "%1es" },
  { "([^aeiou])y$", "%1ies" },
  { "([^f])fe$", "%1ves" },
  { "([lr])f$", "%1ves" },
  { "$", "s" },
}

--- Order matters: ([lr])ves before ([^f])ves so wolves -> wolf, not wolfe.
local SINGULAR_RULES = {
  { "([^aeiou])ies$", "%1y" },
  { "([lr])ves$", "%1f" },
  { "([^f])ves$", "%1fe" },
  { "([cs]h)es$", "%1" },
  { "(ss)es$", "%1" },
  { "([xz])es$", "%1" },
  { "(o)es$", "%1" }, -- heroes/tomatoes; -oe nouns (shoes) are IRREGULARS escapes
  { "([^s])s$", "%1" },
}

local reversed_irregulars ---@type table<string, string>?

---@param plural string
---@return string?
local function irregular_singular(plural)
  if not reversed_irregulars then
    reversed_irregulars = {}
    for singular, p in pairs(IRREGULARS) do
      reversed_irregulars[p] = singular
    end
  end
  return reversed_irregulars[plural]
end

---@param plural string
---@param extra? table<string, string>
---@return string?
local function extra_singular(plural, extra)
  if not extra then
    return nil
  end
  for singular, p in pairs(extra) do
    if p == plural then
      return singular
    end
  end
end

---@param word string
---@return string head, string last
local function split_last(word)
  local head, last = word:match("^(.*_)([^_]+)$")
  if head then
    return head, last
  end
  return "", word
end

---@param last string
---@param rules { [1]: string, [2]: string }[]
---@return string
local function apply_rules(last, rules)
  for _, rule in ipairs(rules) do
    local result, count = last:gsub(rule[1], rule[2], 1)
    if count > 0 then
      return result
    end
  end
  return last
end

---@param word string snake_case, possibly multi-word ("blog_post")
---@param extra? table<string, string> user-supplied singular -> plural overrides
---@return string
function M.pluralize(word, extra)
  local head, last = split_last(word)
  if UNCOUNTABLE[last] then
    return word
  end
  local special = (extra and extra[last]) or IRREGULARS[last]
  if special then
    return head .. special
  end
  return head .. apply_rules(last, PLURAL_RULES)
end

---@param word string snake_case, possibly multi-word ("blog_posts")
---@param extra? table<string, string> user-supplied singular -> plural overrides
---@return string
function M.singularize(word, extra)
  local head, last = split_last(word)
  if UNCOUNTABLE[last] then
    return word
  end
  local special = extra_singular(last, extra) or irregular_singular(last)
  if special then
    return head .. special
  end
  -- already a known singular (status, curve, analysis): leave it alone rather
  -- than letting a rule mangle it (status -> statu)
  if (extra and extra[last]) or IRREGULARS[last] then
    return word
  end
  return head .. apply_rules(last, SINGULAR_RULES)
end

-- exposed for the specs, which round-trip every entry
M.IRREGULARS = IRREGULARS
M.UNCOUNTABLE = UNCOUNTABLE

return M
