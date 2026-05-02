-- license-library standalone / one-shot entry point.
--
-- Parents wanting the two-phase API (prompt early, render content,
-- finalize late) should depend on this archetype with `library: true`
-- and use `require("license").prompt(ctx)` / `.finalize(ctx, opts)`
-- directly — see the README. This script runs when license-library is
-- invoked directly (`archetect render license-library`) or via plain
-- `catalog.render("license", ctx)` without `library: true`.

local context = Context.new()
require("lib").run(context)
return context
