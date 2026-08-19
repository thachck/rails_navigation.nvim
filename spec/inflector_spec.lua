local inflector = require("rails_navigation.inflector")

describe("inflector", function()
  -- { singular, plural } pairs expected to round-trip in both directions
  local round_trips = {
    { "user", "users" },
    { "day", "days" },
    { "category", "categories" },
    { "company", "companies" },
    { "box", "boxes" },
    { "dish", "dishes" },
    { "match", "matches" },
    { "class", "classes" },
    { "address", "addresses" },
    { "wolf", "wolves" },
    { "shelf", "shelves" },
    { "knife", "knives" },
    { "wife", "wives" },
    -- irregulars
    { "person", "people" },
    { "child", "children" },
    { "status", "statuses" },
    { "bus", "buses" },
    { "quiz", "quizzes" },
    { "movie", "movies" },
    -- -se words: must singularize via the plain "s" fallback, not an "[sxz]es" rule
    { "house", "houses" },
    { "case", "cases" },
    { "response", "responses" },
    { "license", "licenses" },
    -- -ve nouns: IRREGULARS escapes from the -ves singular rules (curves -> curf)
    { "curve", "curves" },
    { "wave", "waves" },
    { "move", "moves" },
    { "archive", "archives" },
    -- -o nouns taking -oes, and the -oe escapes from the (o)es rule
    { "hero", "heroes" },
    { "tomato", "tomatoes" },
    { "shoe", "shoes" },
    { "toe", "toes" },
    -- -ie nouns: escapes from the ies rule (cookies -> cooky)
    { "cookie", "cookies" },
    { "zombie", "zombies" },
    -- Latin
    { "analysis", "analyses" },
    -- multi-word: only the last segment is inflected
    { "blog_post", "blog_posts" },
    { "sales_person", "sales_people" },
  }

  it("pluralizes", function()
    for _, pair in ipairs(round_trips) do
      assert.are.equal(pair[2], inflector.pluralize(pair[1]))
    end
  end)

  it("singularizes", function()
    for _, pair in ipairs(round_trips) do
      assert.are.equal(pair[1], inflector.singularize(pair[2]))
    end
  end)

  it("round-trips every built-in irregular", function()
    for singular, plural in pairs(inflector.IRREGULARS) do
      assert.are.equal(plural, inflector.pluralize(singular))
      assert.are.equal(singular, inflector.singularize(plural))
    end
  end)

  it("leaves words that are already singular alone", function()
    -- singularize used to mangle these via the generic rules (status -> statu)
    for singular in pairs(inflector.IRREGULARS) do
      assert.are.equal(singular, inflector.singularize(singular))
    end
  end)

  it("singularizes -oes words not in the irregulars table", function()
    -- the (o)es rule; the pluralize side stays the default +s (torpedos),
    -- matching Rails' own -o quirks
    assert.are.equal("torpedo", inflector.singularize("torpedoes"))
    assert.are.equal("volcano", inflector.singularize("volcanoes"))
  end)

  it("singularizes bases to basis (ActiveSupport parity), overridable for a Base model", function()
    assert.are.equal("basis", inflector.singularize("bases"))
    assert.are.equal("base", inflector.singularize("bases", { base = "bases" }))
  end)

  it("keeps uncountables unchanged", function()
    for word in pairs(inflector.UNCOUNTABLE) do
      assert.are.equal(word, inflector.pluralize(word))
      assert.are.equal(word, inflector.singularize(word))
    end
  end)

  it("honors user-supplied irregulars in both directions", function()
    local extra = { octopus = "octopi" }
    assert.are.equal("octopi", inflector.pluralize("octopus", extra))
    assert.are.equal("octopus", inflector.singularize("octopi", extra))
  end)

  it("prefers user-supplied irregulars over built-in rules", function()
    local extra = { status = "stati" }
    assert.are.equal("stati", inflector.pluralize("status", extra))
    assert.are.equal("status", inflector.singularize("stati", extra))
  end)
end)
