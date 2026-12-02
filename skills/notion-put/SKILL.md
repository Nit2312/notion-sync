---
name: notion-put
description: >
  Push the current chat's full content into Notion (both Chat Log Hub and a
  topic database or named target). Trigger when the user runs "/notion-put",
  "/notion-sync:notion-put", or says "put this in Notion", "save this chat to
  Notion", or "sync this to Notion". Requires Notion MCP tools.
---

# Notion Put

Save the complete current conversation into Notion without summarizing: log every entry into **`Chat Log Hub`** and into an inferred private topic database (or an explicitly named page/database).

In normal runs, infer the topic and write automatically without asking for confirmation beforehand. Only pause to ask in the specific ambiguity, missing-target, uncertain-ownership, or one-time parent-setup cases defined below.

## 0. Discover Tools & Handle Errors

1. **Discover Notion MCP tools** (search, fetch, private/shared listing, create database, create page, update/append page, async-task polling) via tool search if not already loaded.
2. **Inspect actual tool schemas** before calling any tool. Do not assume exact tool names, parameter formats, subscription-tier features (such as Business-only search filters), whether `parent` is optional on database creation, or whether incremental content append is supported. Do not invent unsupported operations.
3. **Stop cleanly on errors (no infinite retries):**
   - **Missing connector:** If no Notion MCP tools are available, tell the user the Notion connector isn't connected and stop.
   - **Authentication failure:** On OAuth/unauthorized errors, tell the user to re-authenticate Notion (via `/mcp` in Claude Code or **Settings > Connectors** in Claude.ai) and stop.
   - **Permission failure:** On workspace guest, admin restriction, or unshared-target errors, state the exact permission failure and stop without retrying.
   - **Rate limit (`429`):** Pause briefly and retry only the failed call at most 1–2 times. If still throttled, stop and report status.
   - **Payload / validation error:** Adjust to the discovered schema or split into smaller chunks; retry only the uncreated/unwritten item.

## 1. Prepare Content & Redact Secrets

1. **Preserve full substance — never summarize:** Generate a clear identification title and write out the complete conversation in full detail (reasoning, explanations, decisions, numbers, dates, commands, code snippets, non-secret config structure, URLs). Organize multi-topic or multi-phase discussions with subheadings and lists for readability, not condensation.
2. **Automatically redact sensitive credentials:** Before writing anything to Notion, scan the prepared content and replace obvious credentials, API keys, bearer/OAuth tokens, private keys, passwords, and `.env` secret values with `[REDACTED]` (keep variable names and surrounding context intact).
3. **Prepare safe chunks:** Respect Notion limits (under 2,000 characters per text block/paragraph, well under 100 child blocks per batch, and well under 500 KB per request and model output limits). For long conversations, split content cleanly at section or paragraph boundaries into ordered chunks.

## 2. Resolve `Chat Log Hub`

1. Search Notion for `"Chat Log Hub"` (case-insensitive) and cross-check with private/shared listing tools if available (do not rely solely on search filters that may be restricted on some plans). Ignore archived/trashed matches if distinguishable.
2. **Disambiguate duplicates:** If multiple active databases match `"Chat Log Hub"`, list the candidates (title, parent/`ancestor-path`, URL) and ask the user which one to use before proceeding.
3. **Create if missing:**
   - Check the discovered database-creation tool schema (e.g., SQL DDL `schema` vs. structured properties).
   - If `parent` may be omitted to create at workspace root, create `"Chat Log Hub"` there as a private database.
   - If `parent` (`page_id`) is required: look for an existing private container page (e.g., `"Chat Log Hub"`, `"Claude Chats"`, `"AI Logs"`). If none exists, **ask the user once** which parent page to place `"Chat Log Hub"` under and stop until they reply.
   - Default schema properties: `Title` (title), `Date` (date), `Tags` (multi-select), `Topic DB` (rich text). Full conversation content goes in the **page body** — do **not** create a `Content` property.
4. **Fetch metadata & inspect schema:** Fetch `Chat Log Hub` before writing to inspect its actual `<data-source>` (`collection://...` URL / `data_source_id`), exact `title`-typed property name (`Title`, `Name`, etc.), and whether `Date` and `Topic DB` properties exist. Resolve IDs within the current session only; do not write local cache files.

## 3. Resolve Topic Destination & Verify Sharing Scope

Check whether the user explicitly named a target (e.g., `/notion-put to my Projects db`, page name, or Notion URL):

- **Explicitly named target:**
  1. Search for (or fetch by URL) the named page or database.
  2. If multiple matches exist, list candidates (type, parent/`ancestor-path`, URL) and ask the user to choose.
  3. **If an explicitly named database does not exist:** Ask the user before creating it — do not auto-create it.
  4. **If target is a database** (shared databases are allowed when explicitly requested): Fetch its metadata to get its `data_source_id` (`collection://...`) and actual schema (`title` property and optional `date` property). Do not assume identical columns or generic date formats across databases; if no `date` property exists, include the date at the top of the page body instead.
  5. **If target is a page:** Handle it as a page target — plan to create a new child subpage under that `page_id` (verify the create-page tool supports `page_id` parenting; if not, tell the user and stop).
- **Inferred topic (default):**
  1. Infer a natural topic from the conversation (e.g., `"Work"`, `"Learning"`, `"Career"`, `"Side Projects"`).
  2. Search for a matching database and **verify private ownership** using available private/shared page listing tools (e.g., `notion-list-private-pages`, `notion-list-shared-pages`) and `ancestor-path` / `visibility` metadata from fetch — do not rely exclusively on search `visibility` fields (which may be absent).
  3. **Never automatically select a shared teamspace or shared database** for an inferred topic. If a candidate's ownership or sharing scope cannot be established confidently, **ask the user rather than guessing**.
  4. If multiple private databases match, list them and ask the user to clarify.
  5. If no suitable private database exists, create a new database named after the inferred topic with `Title` (title), `Date` (date), and `Tags` (multi-select). If `parent` (`page_id`) is required, place it under `Chat Log Hub`'s private parent page (or ask once if no parent page is known). Fetch the new database's metadata/schema before writing.

## 4. Validate & Write Sequentially

1. **Validate both destinations first:** Fetch metadata for both the topic destination (`data_source_id` or `page_id` + exact property schema) and `Chat Log Hub` (`data_source_id` + exact property schema) before creating either page.
2. **Map properties strictly from the discovered tool & database schemas:**
   - Populate the discovered `title` property (`Title`, `Name`, etc.).
   - Populate a `date` property **only if one exists**, using the exact date field structure exposed by the MCP tool schema (e.g., expanded keys such as `"date:<Prop>:start"` and `"date:<Prop>:is_datetime"` when required). Do not assume generic `"Date": "YYYY-MM-DD"` formats; if no `date` property exists, put the date in the page body header.
   - In `Chat Log Hub`, set `Topic DB` (if present) to the topic destination name with a clickable Notion link (e.g., `[Topic Name](https://www.notion.so/...)` or native database mention).
3. **Write sequentially with synchronous chunk control (same process for both destinations):**
   - **First — Topic destination:** Create the entry in the topic database (using its `data_source_id` when required) or under the named parent `page_id`.
   - **Second — `Chat Log Hub`:** Only after the topic destination write (including all chunks) completes, create the duplicate entry in `Chat Log Hub` with the exact same full redacted content (never shortened or abbreviated) and `Topic DB` link.
   - **Chunked append for long content:**
     - Where supported by the MCP tool, pass `allow_async: false` on page creation and append calls so IDs and saved state are immediately ready.
     - If asynchronous execution is used or returned (e.g., an `async_task` response), poll the returned task (via the discovered async-task status tool) until it succeeds **before** appending the next chunk.
     - **Never** append a subsequent chunk before the previous create or append operation succeeds.
     - If content exceeds one create call, verify the server supports incremental append (e.g., `insert_content` at end of page), create the page with properties and the first chunk(s), and append remaining chunks sequentially in order. If append is unsupported and one call cannot hold the full conversation, stop and tell the user honestly rather than silently truncating or summarizing.
   - **Verify completeness in both pages:** Confirm every create and append call succeeded without warnings; if any chunk status is uncertain, fetch the page to verify all chunks landed in both destination pages.
4. **Partial failure & idempotent retry handling:**
   - **Never** recreate a page that already succeeded just because the second destination (or a later append) failed.
   - If the topic entry succeeds and `Chat Log Hub` fails (or an append stops mid-way), retry only the failed operation once if safe (e.g., transient `429`).
   - If it still fails, report **partial success**: give the URL of the succeeded page, state which destination or chunk failed and why, and on a manual retry check for an existing matching title + date in the succeeded destination before creating anything new.

## 5. Confirm

- **Full success:** One concise line stating the destination and direct links to both the topic entry and `Chat Log Hub` entry.
- **Partial success:** Report the created page URL clearly alongside the remaining failure details.
