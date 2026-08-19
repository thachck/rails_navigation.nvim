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

  it("keeps uncountables unchanged", function()
    for _, word in ipairs({ "sheep", "fish", "series", "species", "equipment" }) do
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
