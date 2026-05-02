-- license-library main module.
--
-- Consumers that mount this archetype with `library: true` under the
-- catalog key `license` reach this module via `require("license")`.
-- The archetype's own shim script reaches it via `require("lib")` —
-- the archetype root is on package.path with a `?/init.lua` pattern.
--
-- Two-phase API — mirrors scm-library's shape so parent archetypes
-- can prompt for license intent up front, render content (some of
-- which may reference the chosen license), then write the LICENSE
-- file last:
--
--     local license = require("license")
--     license.prompt(context)
--     directory.render("contents/…", context)
--     license.finalize(context, { destination = project_dir })
--
-- One-shot API for the common case:
--
--     license.run(context, { destination = project_dir })
--
-- Control is entirely via context — anything the user can answer
-- interactively can equally be supplied via `-a key=value` or a YAML
-- answers file.

local M = {}

-- Catalog of supported licenses. The `file` field names the full
-- LICENSE text template; `header` names the short source-file notice
-- (used by parents that embed license headers in generated code).
--
-- `archetype.include_path(...)` auto-prefixes the relative path with
-- whatever catalog map-key the parent mounted this library under, so
-- consumer templates can `{% include components.license.header_include %}`
-- without knowing or hardcoding the prefix.
M.licenses = {
    ["Apache-2.0"] = {
        spdx   = "Apache-2.0",
        name   = "Apache License 2.0",
        file   = archetype.include_path("licenses/LICENSE-apache-2.0.atl"),
        header = archetype.include_path("headers/apache-2.0-header.atl"),
    },
    ["MIT"] = {
        spdx   = "MIT",
        name   = "MIT License",
        file   = archetype.include_path("licenses/LICENSE-mit.atl"),
        header = archetype.include_path("headers/mit-header.atl"),
    },
    ["GPL-3.0"] = {
        spdx   = "GPL-3.0-only",
        name   = "GNU General Public License v3.0",
        file   = archetype.include_path("licenses/LICENSE-gpl-3.0.atl"),
        header = archetype.include_path("headers/gpl-3.0-header.atl"),
    },
    ["BSD-3-Clause"] = {
        spdx   = "BSD-3-Clause",
        name   = "BSD 3-Clause License",
        file   = archetype.include_path("licenses/LICENSE-bsd-3-clause.atl"),
        header = archetype.include_path("headers/bsd-3-clause-header.atl"),
    },
}

M.NONE = "None"

-- Prompt for the license choice (if not already set) and contribute
-- `components.license` to the context. This phase is pure context —
-- no files are written.
--
-- The default is `None` — licensing is opt-in. This keeps `-D` /
-- `--use-defaults-all` runs from quietly stamping a license onto a
-- project the user didn't explicitly ask to license. Callers who
-- want a different default for their particular archetype can pass
-- `opts.default` (e.g., a corporate archetype defaulting to
-- `Apache-2.0`).
--
-- If author_name is missing, prompts for it as a standalone fallback.
-- In normal composition with author-prompts-library the key is
-- already populated (archetect seeds it from ~/.gitconfig at startup
-- too), so the fallback rarely fires. It exists to keep the library
-- usable standalone.
function M.prompt(context, opts)
    opts = opts or {}
    if not context:get("license") then
        context:prompt_select("License:", "license",
            { "Apache-2.0", "MIT", "GPL-3.0", "BSD-3-Clause", M.NONE },
            {
                default = opts.default or M.NONE,
                help = "SPDX license identifier for the generated project. "
                    .. "Default is None — opt in explicitly with -a license=Apache-2.0 "
                    .. "(or any other SPDX id) for headless runs.",
            })
    end

    local choice = context:get("license")
    local info = M.licenses[choice]

    -- Only prompt for author_name when an actual license was chosen —
    -- the name is for the copyright line, which no template needs
    -- when license is None.
    if info and not context:get("author_name") then
        context:prompt_text("Author Name:", "author_name", {
            placeholder = "Your Name",
            help = "Used in the copyright line. Defaults to user.name "
                .. "from ~/.gitconfig when present.",
        })
    end

    if info then
        -- Merge rather than clobber — parents may already be building
        -- a `components` map with entries from other libraries.
        local components = context:get("components") or {}
        components.license = {
            spdx           = info.spdx,
            name           = info.name,
            file           = "LICENSE",
            header_include = info.header,
        }
        context:set("components", components)
    end

    return context
end

-- Render the LICENSE file into the destination directory. No-op when
-- license == "None".
--
-- `opts.destination` is relative to Location.Destination (i.e. the
-- archetect -d flag). Typically a parent passes their project dir so
-- the LICENSE lands inside it: `{ destination = repo_name }`. Omit to
-- render at Location.Destination root.
function M.finalize(context, opts)
    local choice = context:get("license")
    if not choice or choice == M.NONE then
        return context
    end

    local info = M.licenses[choice]
    if not info then
        log.warn("license-library: unknown license '" .. tostring(choice) .. "' — skipping.")
        return context
    end

    opts = opts or {}
    local dest = "LICENSE"
    if opts.destination and opts.destination ~= "" then
        dest = opts.destination .. "/LICENSE"
    end

    file.render(info.file, context, { destination = dest })
    return context
end

-- Convenience: prompt + finalize. Used by the standalone archetype
-- shim and by parents that don't need to render content between the
-- two phases.
function M.run(context, opts)
    M.prompt(context)
    M.finalize(context, opts)
    return context
end

return M
