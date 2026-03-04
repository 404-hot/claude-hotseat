# Configuring Personal API Keys in the Hotseat Terminal

## Why This May Be Needed

When you run `Sync-ClaudeMcp`, it copies your entire MCP server configuration from your primary Claude account into the hotseat directory. This means the hotseat gets all the same tools — which is the goal.

However, some API keys are tied to your personal identity. A GitHub Personal Access Token (PAT), for example, is issued to your GitHub account. If you use the same PAT in the hotseat terminal, any actions taken there will appear in GitHub as coming from you personally. That may be fine, or you may need to swap in a different token for the company account. Either way, here's how to do it.

---

## Where the Hotseat Config Lives

```
C:\Users\<YourName>\.claude-hotseat\.claude.json
```

This file is created by Claude Code the first time you log in to the hotseat account. It holds your hotseat OAuth credentials and the MCP server configuration copied by `Sync-ClaudeMcp`.

---

## How to Edit It

1. Open `~\.claude-hotseat\.claude.json` in any text editor (Notepad, VS Code, etc.).
2. Find the `mcpServers` section.
3. Locate the server entry whose key you want to change.
4. Replace the value of the relevant key in that server's `env` block.
5. Save the file.
6. Restart the hotseat terminal for the change to take effect.

### Example: Replacing a GitHub PAT

Before:
```json
"github": {
  "command": "node",
  "args": ["C:\\path\\to\\github-mcp\\index.js"],
  "env": {
    "GITHUB_PERSONAL_ACCESS_TOKEN": "ghp_yourPersonalToken123"
  }
}
```

After (company token substituted):
```json
"github": {
  "command": "node",
  "args": ["C:\\path\\to\\github-mcp\\index.js"],
  "env": {
    "GITHUB_PERSONAL_ACCESS_TOKEN": "ghp_companyToken456"
  }
}
```

---

## Warnings

**Never commit this file to git.** It contains auth tokens and API keys. It is already excluded by the repo's `.gitignore`, but be careful if you're copying or moving it manually.

**`Sync-ClaudeMcp` will overwrite your edits.** When you run `Sync-ClaudeMcp`, it replaces the entire `mcpServers` block in `~\.claude-hotseat\.claude.json` with a fresh copy from your primary config. Any manual key substitutions you made will be lost. If you need a permanent override, you'll need to re-apply it after each sync, or avoid running `Sync-ClaudeMcp` unless your primary MCP config has actually changed.
