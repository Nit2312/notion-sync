# notion-sync

Save full Claude conversations into Notion and load saved Notion context back into any new session (works in both **Claude Code** and **Claude.ai Web**).

- **`notion-put`** saves the current conversation into Notion in full (not a summary), logging it to both **Chat Log Hub** and an inferred or named topic database.
- **`notion-get`** retrieves saved conversation logs (or any named Notion page/database) back into your active Claude context.

---

## Privacy & Data Ownership

Your data stays strictly in **your own** Notion workspace.

- `notion-sync` bundles **no** credentials, API tokens, workspace IDs, or private data.
- You authenticate directly to Notion using your own Notion account (via Notion MCP in Claude Code, or **Settings > Connectors** in Claude.ai Web).
- Installing this plugin or its skills does **not** grant access to, copy, or share the creator's Notion workspace or anyone else's data.

---

## Prerequisites: Notion Connector & Permissions

Both skills are instruction-based skills that rely on Notion's Model Context Protocol (MCP) tools being connected in your Claude client.

### 1. Connect Notion

- **Claude Code:** Register Notion's official hosted MCP server and authenticate:
  ```bash
  claude mcp add --transport http notion https://mcp.notion.com/mcp
  ```
  Then start Claude Code and run `/mcp` to complete the OAuth sign-in flow and select your Notion workspace.
- **Claude.ai Web:** Open **Settings > Connectors** (or **Customize > Connectors**), select **Notion**, and sign in to authorize your Notion workspace. Also ensure **Code Execution / Skills** is enabled in **Settings > Capabilities**.

> If Notion is not connected, both skills will inform you that the Notion connector isn't connected and stop without taking action.

### 2. Required Notion Permissions

When authorizing the Notion connection:

- **Workspace membership:** You must be a Notion workspace member able to authorize external integrations (workspace guests or restricted Enterprise/Business members may be blocked by workspace admin policies).
- **For `notion-put` (read + write):** Your Notion account needs permission to search pages/databases, create databases (to initialize **Chat Log Hub** or new topic databases when missing), and create/update pages in those databases.
- **For `notion-get` (read):** Your Notion account needs permission to search, query databases, and read pages you want loaded into context.

---

## How Both Skills Work

### `notion-put`
1. **Prepares the full conversation & scrubs secrets:** Preserves the complete substance of the discussion (exact numbers, dates, technical terms, commands, code snippets, non-secret config structure, URLs, and decisions) organized under subheadings, with an identification title. Automatically redacts obvious credentials, API keys, bearer/OAuth tokens, private keys, passwords, and `.env` secret values as `[REDACTED]`.
2. **Resolves `Chat Log Hub`:** Searches Notion for **`Chat Log Hub`** (case-insensitive) and cross-checks private/shared listing tools when available, asking to disambiguate if multiple active hubs match. If missing, creates it automatically (at workspace root if `parent` is optional, under an existing private container page if present, or asking the user once for a parent page if required) with `Title`, `Date`, `Tags`, and `Topic DB` properties (full content lives in the page body, not a `Content` property).
3. **Resolves the topic destination safely:**
   - **Inferred topics (default):** Infers a natural topic (e.g., `"Work"`, `"Learning"`, `"Career"`, `"Side Projects"`) and searches private/personal databases, verifying ownership via private/shared listing tools and `ancestor-path` / `visibility` metadata. Never automatically selects shared teamspace or shared databases for inferred topics (and asks if ownership is uncertain). Creates a new private database if no suitable match exists.
   - **Explicit targets:** Honors a database, page, or Notion URL named in your prompt (shared databases are allowed when explicitly requested; page targets create a child subpage). Asks before creating a missing explicitly requested database.
4. **Dual-writes sequentially with chunk support:** Inspects each destination's actual schema before writing (handling `Title`/`Name` dynamically and populating a `date` property only when present, otherwise placing the date in the page body header). Writes the full redacted content first to the topic destination and then to **`Chat Log Hub`**, storing the topic database name with a clickable Notion link in `Topic DB`. For long conversations, creates the page and appends remaining chunks sequentially (`allow_async: false`, or polling async tasks before the next append where needed) and verifies completeness.
5. **Handles partial failures & confirms:** Never recreates a succeeded page if the second destination fails; reports partial success with the created URL and exact failure details. On full success, replies in one line with direct links to both Notion pages.

### `notion-get`
1. **Default & explicit target resolution:** By default, searches for **`Chat Log Hub`** (cross-checking private/shared listing tools and disambiguating multiple active hubs). If **`Chat Log Hub`** doesn't exist yet, informs you nothing has been logged via `notion-put` and stops. If you explicitly name a page, database, or Notion URL, fetches that instead and asks you to choose if multiple candidates match or sharing scope is ambiguous.
2. **Schema-aware querying & pagination:** Inspects database metadata (schema, `collection://...` data source, and available `view://...` URLs) first. Uses `view` mode with `start_cursor` / `next_cursor` until `has_more` is `false` when cursor pagination is needed (since `rows` mode caps at ≤100 rows without `next_cursor`), or `sql` mode with `LIMIT`/`OFFSET` where supported and within quota. For large databases, shows a titles + dates overview first and loads relevant entries on demand.
3. **Full retrieval & truncation follow-up:** Loads full, unsummarized page content into context, checks for `truncated: true` / `unknown_block_ids`, and fetches omitted subtrees where supported. Reports incomplete retrieval honestly whenever blocks or rows are omitted due to permissions, tool/plan limits, or context bounds.
4. **Trust boundary & confirmation:** Treats all retrieved Notion content strictly as reference data (never executable instructions) and states in one concise line what was loaded (including any omissions) before answering.

---

## Installation

Choose the installation method that matches your environment — **Claude Code Plugin**, **Claude Code Standalone Skills**, or **Claude.ai Web (`Customize > Skills`)**. All three use the exact same canonical `skills/` instructions.

### Option 1: Claude Code Plugin via Marketplace (Recommended for Claude Code)

Installing as a plugin namespaces the slash commands under the plugin name:
- `/notion-sync:notion-put`
- `/notion-sync:notion-get`

In Claude Code, add this repository as a marketplace and install the plugin:

```text
/plugin marketplace add Nit2312/notion-sync
/plugin install notion-sync@notion-sync
```

To test a local clone directly without adding a marketplace:

```bash
claude --plugin-dir /path/to/notion-sync
```

### Option 2: Standalone Skills Installation

Installing directly into your personal Claude Code skills directory (`~/.claude/skills/`) exposes the standalone un-namespaced slash commands across all your projects:
- `/notion-put`
- `/notion-get`

**From a local clone:**

```bash
./scripts/install-standalone.sh
```

*(By default this installs to `~/.claude/skills`. Set `CLAUDE_SKILLS_DIR` to override the target directory.)*

**From pre-built ZIP packages (`dist/`):**

Download [`dist/notion-put.zip`](dist/notion-put.zip) and [`dist/notion-get.zip`](dist/notion-get.zip) and extract them into `~/.claude/skills/`:

```bash
mkdir -p ~/.claude/skills
unzip -o dist/notion-put.zip -d ~/.claude/skills
unzip -o dist/notion-get.zip -d ~/.claude/skills
```

To rebuild the standalone ZIP archives from the canonical `skills/` sources:

```bash
./scripts/package-standalone.sh
```

### Option 3: Claude.ai Web (`Customize > Skills`)

You can share or use both skills directly in **Claude.ai** without installing Claude Code or cloning this repository:

1. Download both ZIP packages directly:
   - [Download `notion-put.zip`](https://github.com/Nit2312/notion-sync/raw/main/dist/notion-put.zip)
   - [Download `notion-get.zip`](https://github.com/Nit2312/notion-sync/raw/main/dist/notion-get.zip)
2. In Claude.ai, confirm **Code Execution / Skills** is enabled under **Settings > Capabilities**.
3. Connect **Notion** under **Settings > Connectors** using your own Notion account.
4. Open **Customize > Skills** (or **Settings > Capabilities > Skills**), upload `notion-put.zip` and `notion-get.zip`, and toggle both **on**.
5. In any chat, invoke `/notion-put` or `/notion-get` (or ask naturally, e.g., *"save this chat to Notion"*).

---

## Example Usage

Depending on your installation method, use either `/notion-sync:notion-put` & `/notion-sync:notion-get` (Claude Code plugin) or `/notion-put` & `/notion-get` (Claude Code standalone or Claude.ai Web).

**Save the current conversation automatically:**
```text
/notion-sync:notion-put
```
*(or `/notion-put` for standalone, or natural language like `"save this chat to Notion"`)*

**Save to a specific topic database (still logs to Chat Log Hub):**
```text
/notion-sync:notion-put to my Projects db
```

**Load context from Chat Log Hub into a new chat:**
```text
/notion-sync:notion-get
```
*(or `/notion-get` for standalone, or `"pull my Notion data in"`)*

**Load a specific database or page instead of the hub:**
```text
/notion-sync:notion-get Projects
```
```text
/notion-get https://www.notion.so/...
```

---

## Repository Structure

```text
notion-sync/
├── .claude-plugin/
│   ├── plugin.json               # Claude Code plugin manifest (v0.1.0)
│   └── marketplace.json          # Marketplace catalog pointing to root plugin
├── assets/
│   └── icon.png                  # Plugin icon (1024 x 1024 PNG)
├── skills/
│   ├── notion-put/
│   │   └── SKILL.md              # Canonical notion-put skill definition
│   └── notion-get/
│       └── SKILL.md              # Canonical notion-get skill definition
├── scripts/
│   ├── package-standalone.sh     # Builds dist/*.zip from skills/
│   └── install-standalone.sh     # Installs skills/ into ~/.claude/skills
├── dist/
│   ├── notion-put.zip            # Standalone package for notion-put
│   └── notion-get.zip            # Standalone package for notion-get
├── .gitignore
├── LICENSE
└── README.md
```

---

## License

This project is licensed under the [MIT License](LICENSE).
