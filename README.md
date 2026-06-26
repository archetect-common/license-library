# license-library

Production-grade Archetect library for licensing. Prompts for a
license choice, renders the full SPDX-canonical LICENSE text into the
destination, exposes ATL include partials for source-file header
notices, and contributes a `components.license` map that parent
archetypes can weave into manifests and templates.

## Supported licenses

| Choice | SPDX | LICENSE file | Source header |
|---|---|---|---|
| `Apache-2.0` | `Apache-2.0` | Full verbatim text, prefixed with a generated copyright line | Short "Licensed under the Apache License…" notice |
| `MIT` | `MIT` | Full text with copyright | Same text (MIT is short enough that the header is the license) |
| `GPL-3.0` | `GPL-3.0-only` | Full verbatim text | Short "This program is free software…" notice |
| `BSD-3-Clause` | `BSD-3-Clause` | Full text with copyright | Same text |
| `None` | — | No file rendered | No header |

Copyright substitutions use `{{ year() }}` (archetect built-in) and
`{{ author_name }}` (from the context — see Contract below).

## API shape

license-library exposes a Lua module via `lib/init.lua`, surfaced to
consumers as `require("license")` when they mount it with
`library: true`:

| Call | When to use it |
|---|---|
| `license.prompt(context, opts?)` | Early — prompts for license, contributes `components.license`, no files written. Default is `None` (opt-in); `opts.default` overrides for archetypes that want a different default |
| `license.finalize(context, opts)` | Late — writes LICENSE into `opts.destination`. No-op when `license == "None"` |
| `license.run(context, opts)` | One-shot combo of the two |
| `license.licenses` | Registry table: `license.licenses["MIT"]` etc. Useful for introspection |
| `license.NONE` | String constant `"None"` for comparisons without magic strings |

The split exists so parents can insert work **between** the two
phases — most commonly, rendering project content that needs to know
the license before the LICENSE file itself is written.

## Contract

`license.prompt` and `license.finalize` both require `author_name` in
the context when the chosen license isn't `None`. The normal path is
to compose this library with author-prompts-library (which enforces
the `author_name` + `author_email` → `author_full` contract). When
used standalone, `license.prompt` will fall back to prompting for
`author_name` itself so the library remains self-sufficient.

`author_name` is typically pre-populated by archetect from
`~/.gitconfig` (`user.name`), so the fallback prompt rarely fires in
practice.

## Usage — parent with content rendering (two-phase)

```yaml
# parent archetype.yaml
catalog:
  license:
    source: "https://github.com/archetect-common/license-library.git#v1"
    library: true
```

```lua
-- parent archetype.lua
local license = require("license")

-- 1. Gather license intent up front.
license.prompt(context)

-- 2. Render project content. Templates can reference
--    `components.license.spdx`, `components.license.name`, etc.
directory.render("contents/base", context)

-- 3. Write the LICENSE file into the project directory.
license.finalize(context, { destination = project_dir })
```

## Usage — parent one-shot

When there's nothing to do between prompt and finalize, use `run`:

```lua
require("license").run(context, { destination = project_dir })
```

## Usage — `catalog.render()` one-shot

Skip `library: true` when you don't need to split prompt from file writes. The
shim calls `run(context)` which handles both phases in one shot, and the
catalog-level `destination` controls where `LICENSE` is written:

```yaml
# parent archetype.yaml
catalog:
  license:
    source: "https://github.com/archetect-common/license-library.git#v1"
```

```lua
-- parent archetype.lua
-- Pre-set license to skip the interactive prompt.
context:set("license", "MIT")
context:merge(catalog.render("license", context, { destination = context:get("project-name") }))
-- context now has components.license.spdx, components.license.name, etc.
```

Use `context:merge()` to absorb `components.license.*` into the parent context.

## Standalone usage

```
archetect render https://github.com/archetect-common/license-library.git#v1
```

Prompts for license (and for `author_name` if git config isn't set),
then renders `LICENSE` at the destination root.

## Context keys

### Input (pre-set any of these to skip the corresponding prompt)

| Key | Values |
|---|---|
| `license` | `Apache-2.0`, `MIT`, `GPL-3.0`, `BSD-3-Clause`, `None`. Default: `None` — licensing is opt-in |
| `author_name` | Any string — pre-populated from `~/.gitconfig` when present |

### Output

| Field | Example | Notes |
|---|---|---|
| `components.license.spdx` | `Apache-2.0` | Exact SPDX identifier (GPL maps to `GPL-3.0-only`) |
| `components.license.name` | `Apache License 2.0` | Human-readable name |
| `components.license.file` | `LICENSE` | Path relative to the project — always `LICENSE` |
| `components.license.header_include` | `license/headers/apache-2.0-header.atl` | Include path for the source-file header — auto-prefixed with the parent's chosen catalog map-key |

Existing keys in `context.components` are preserved — the library
merges its `license` entry rather than clobbering the whole map.

When `license == "None"`, `components.license` is not set. Templates
should treat it as optional.

## Including a license header in source files

`components.license.header_include` carries a path that's already
prefixed with whatever catalog map-key the parent mounted this library
under. Consumer templates can include it directly without knowing or
hardcoding the prefix:

```
{% if components and components.license %}
{% include components.license.header_include %}
{% endif %}
```

The library builds the path via `archetype.include_path(...)` (Archetect 3
runtime API), which auto-prefixes the parent's chosen catalog map-key.
A parent that mounted under the conventional `license` catalog key sees:

```
license/headers/apache-2.0-header.atl
license/headers/mit-header.atl
license/headers/gpl-3.0-header.atl
license/headers/bsd-3-clause-header.atl
```

…and a parent that mounted under, say, `legal:` would see
`legal/headers/...` instead — with no code change in either the parent
or this library. Standalone runs fall back to the conventional `license`
prefix.
