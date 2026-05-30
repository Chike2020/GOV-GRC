# GovGRC SaaS — Setup Guide

Multi-user SaaS conversion of the GovGRC Federal Compliance Platform.

## What's included

| File | Purpose |
|------|---------|
| `index.html` | Sign in / Create organization (auth page) |
| `app.html` | Main dashboard (converted from single-user) |
| `config.js` | Your Supabase credentials (you fill this in) |
| `supabase/schema.sql` | Database schema + Row Level Security policies |
| `supabase/functions/chat/index.ts` | Edge Function — calls Claude API for AI Advisor |

---

## Setup (5 steps, ~15 minutes)

### Step 1 — Create a Supabase project

1. Go to [https://supabase.com](https://supabase.com) and sign up (free)
2. Click **New project**, pick a name (e.g. `govgrc`), set a database password, choose a region
3. Wait ~2 minutes for the project to spin up

### Step 2 — Run the database schema

1. In your Supabase dashboard, click **SQL Editor** in the left sidebar
2. Click **New query**
3. Open `supabase/schema.sql` from this folder, copy the entire contents, paste into the editor
4. Click **Run** (green button)
5. You should see "Success. No rows returned."

### Step 3 — Configure `config.js`

1. In Supabase dashboard → **Project Settings** → **API**
2. Copy **Project URL** (looks like `https://abcdefghij.supabase.co`)
3. Copy **anon public** key (long JWT string under "Project API keys")
4. Open `config.js` in this folder and replace the placeholder values:

```js
window.GOVGRC_CONFIG = {
  supabaseUrl:     'https://YOUR_PROJECT_REF.supabase.co',   // ← paste here
  supabaseAnonKey: 'YOUR_ANON_PUBLIC_KEY_HERE',              // ← paste here
};
```

### Step 4 — Deploy the AI Edge Function

The AI Advisor chat requires a Supabase Edge Function that calls the Claude API.

**Install Supabase CLI** (if you don't have it):
```bash
# macOS / Linux
brew install supabase/tap/supabase

# Windows (PowerShell, run as Administrator)
scoop bucket add supabase https://github.com/supabase/scoop-bucket.git
scoop install supabase
```

**Log in and link your project:**
```bash
supabase login
supabase link --project-ref YOUR_PROJECT_REF
# (find YOUR_PROJECT_REF in Project Settings → General → Reference ID)
```

**Deploy the function:**
```bash
supabase functions deploy chat --project-ref YOUR_PROJECT_REF
```

**Set your Anthropic API key as a secret:**
```bash
supabase secrets set ANTHROPIC_API_KEY=sk-ant-api03-...
```
Get your Anthropic API key at [https://console.anthropic.com](https://console.anthropic.com).

### Step 5 — Open the app

Open `index.html` in your browser (double-click the file, or serve it locally).

**First time:** Click **Create Organization** tab, fill in your org name, your name, email, and password. This creates your tenant and seeds all 15 frameworks.

**Invite teammates:** Once logged in, go to **Team** in the sidebar → **Invite Member**. Copy the generated link and send it to your colleague.

---

## Architecture

```
Browser (index.html / app.html)
    │
    ├── Supabase Auth          — email/password, session JWTs
    ├── Supabase Postgres      — per-org data (frameworks, gaps, docs, chat)
    │   └── Row Level Security — each org only sees its own data
    └── Supabase Edge Function — /functions/v1/chat
            └── Claude API     — claude-sonnet-4-6
```

### Multi-tenancy model

- Each **Organization** is a tenant with its own isolated data
- **Profiles** belong to an org with a role: `admin | editor | viewer | member`
- All tables use Row Level Security — a user in Org A can never read Org B's data
- The `my_org_id()` SQL function drives all RLS policies

### User roles

| Role | Can do |
|------|--------|
| `admin` | Everything — invite users, update scores, close gaps |
| `editor` | Update framework scores, add/close gaps, use AI |
| `member` | View all data, use AI Advisor |
| `viewer` | Read-only |

---

## Local development

If you want to run everything locally:

```bash
# Install dependencies
supabase start          # starts local Postgres + Auth + Edge Functions

# Update config.js to point to local Supabase
# supabaseUrl: 'http://localhost:54321'
# supabaseAnonKey: (printed by supabase start)

# Serve the HTML files
npx serve .             # or just open index.html directly in a browser
```

---

## Deploying to production

The HTML files are static — host them anywhere:

- **Vercel / Netlify**: drag the folder into the dashboard
- **GitHub Pages**: push to a repo, enable Pages
- **Supabase Storage**: upload as a public bucket and set `index.html` as the root

Update `config.js` with your production Supabase URL/key before deploying.

---

## Troubleshooting

| Problem | Fix |
|---------|-----|
| "Auth session not found" loop | Make sure `config.js` has the correct URL and anon key |
| AI chat shows "Not deployed" | Run `supabase functions deploy chat` and set `ANTHROPIC_API_KEY` |
| "permission denied for table" | Re-run `schema.sql` — RLS policies may not have been applied |
| Blank frameworks page | New org should auto-seed on signup; or manually insert rows into `frameworks` table |
| Invite link doesn't work | Make sure the recipient signs up with the exact email in the invite URL |
