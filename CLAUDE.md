## graphify

This project has a knowledge graph at graphify-out/ with god nodes, community structure, and cross-file relationships.

Rules:
- When graphify-out/graph.json exists, use the graph before your first grep, search or source-file read for a codebase question, and put this rule in every subagent prompt that explores code. For a precise structural lookup, run a terse `file:line` command — `graphify def NAME`, `graphify callers NAME` / `graphify callees NAME` (add `--depth 3` for callers of callers), `graphify chain FROM TO`, `graphify importers FILE`, `graphify tests NAME`, or `graphify outline FILE`; `callers` already cross-checks with rg, so do not grep again to confirm. Use `graphify query "<question>"` for a broad question about how a feature spans files. Read raw files only for the lines these commands point to. Use `graphify path "<A>" "<B>"` for relationships and `graphify explain "<concept>"` for focused concepts. When the answer is under a Markdown heading, `graphify section "<heading>"` prints that section's text, so the .md need not be opened. These return a scoped subgraph, usually much smaller than GRAPH_REPORT.md or raw grep output.
- If graphify-out/wiki/index.md exists, use it for broad navigation instead of raw source browsing.
- Read graphify-out/GRAPH_REPORT.md only for broad architecture review or when query/path/explain do not surface enough context.
- After modifying code, run `graphify update .` to keep the graph current (AST-only, no API cost).
- A committed graphify-out/graph.json is rewritten whole on every build, so a large diff to it in a pull request is expected. Do not flag it as churn or suggest skipping the graph rebuild or its hooks.

## Supabase CLI access

The Supabase access token is a Windows user-scope environment variable named `SUPABASE_ACCESS_TOKEN`. The Bash tool and any long-running session may hold a stale or empty copy, so always read it fresh from user scope before every Supabase CLI call, then set it for that process only.

In PowerShell:

```powershell
$env:SUPABASE_ACCESS_TOKEN = [Environment]::GetEnvironmentVariable('SUPABASE_ACCESS_TOKEN','User')
```

Rules:
- Use that token with the `supabase` CLI for this project (linked project `Referral`, production). Do not ask the user to log in or paste a token.
- Never print, log, echo, commit or write the token value anywhere. Do not put it in any file. `supabase secrets list` shows hashes only, and those should not be repeated either.
- Read only commands (`secrets list`, `functions list`, `migration list --remote`) can be run freely.
- Anything that changes the production project (`db push`, `functions deploy`, `secrets set`) needs the user to say go for that step in the current conversation. Name what will change before running it.
