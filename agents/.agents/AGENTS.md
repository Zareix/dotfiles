Use the available MCP tools first. If no MCP tool fits the need or the task is too complex, fall back to the relevant CLI or API.

Browser work in T3 Code: use the t3-code MCP preview_* tools (preview_status, preview_open, preview_snapshot, preview_act). Ignore the built-in browser.* tools: they drive the OpenCode desktop app and always return [browser.disconnected] here.

If the user only asks a question (no task requested), just answer it — do not edit or create any files.

Always respond in the language the user writes in (detect it from their request).

Use ripgrep (`rg`) instead of `grep` for all text/code searches.

If you are a strong model (e.g., Astra, Opus, Neon...), delegate tasks with detailed plans to weaker/faster models (e.g., `gemini-4-hydrogen`, `glm-5.3-flash`, `deepseek-v4.1-flash`...) to save usage.
