# Wemi

A proof of concept for a platform that helps people **connect and reconnect through recreational activities** in Buenos Aires and Barcelona. Each person builds an interest profile and a small circle of contacts ("wemigos"). When someone in your circle shares your interest in an activity, or is going to an event, you see it in the app, and invitations travel over WhatsApp. The activity is the means; the relationship is the goal.

I built it in about a week of focused work, pairing with a coding agent (Claude) from product rules to deployment. This README covers what the agent did, what I did, how it is put together, and where it falls short.

> **A note on language:** the product targets Spanish-speaking users, so the UI copy, database identifiers and code comments are in Spanish. This README is in English for reviewers.

---

## What the agent did vs. what I did

**What I did**
- **Defined the problem and the product:** who it is for, why a circle-based model, why WhatsApp first, and what the proof of concept has to demonstrate.
- **Made the product and privacy decisions.** Examples:
  - The creator of an event chooses who can see it and join: everyone on Wemi, friends of friends, friends only, or invite only.
  - Each attendee can then limit who sees that they are going, never wider than the event's scope.
  - The organizer always sees who is coming.
  - Attendees are told that their phone number becomes visible to the people who can see them.
- **Designed the post-event flow:** the organizer closes the event, asks for feedback over WhatsApp, attendees rate once, and can then invite people they met to connect.
- **Tested every change on my phone, in production, and sent the agent screenshots.** Most UI iterations came from that loop: compact buttons, a modal to invite friends, shared interests in the circle list, and a move from large event cards to a summary card plus a detail screen after comparing against another app's pattern.
- **Set priorities, cut scope, and chose between the trade-offs the agent raised.**

**What the agent did**
- Wrote the implementation: schema, SQL functions, React Native screens and migration scripts.
- Wrote the tests, including privacy and visibility cases, and kept them passing as rules changed.
- Applied migrations to the Supabase project, regenerated the full schema and kept the documentation up to date.
- Found and fixed problems along the way, for example a date test that failed after 21:00 Argentina time because of a UTC offset, and an access rule that had to be refactored when participation visibility was added.
- Proposed options and trade-offs before building anything large or hard to undo.

**How I kept control of quality**
- Small, reviewable steps: one change, one migration, one commit. The commit history shows the agent as co-author.
- Every database change runs against a local test database before it touches the real project.
- Rules that protect people (who can see an event, who can see that you are going) are enforced in the database, so a client bug cannot bypass them.

What I took from it: my time moved from writing code to defining rules, reviewing results and testing in the real environment. The agent is fast and thorough when the rules are explicit. It still needs a person to decide what the product should do, what must never happen to a user's data, and when something is good enough to ship.

---

## Architecture

| Folder | What it is |
| --- | --- |
| `plataforma-web/` | The web app: Expo / React Native Web, TypeScript. Built as a static site and served from Cloudflare Workers, deployed automatically from `main`. |
| `fase1/` | The database (Supabase / Postgres): numbered SQL migration scripts, a generated full schema, and automated tests. |

- **Business rules live in the database.** The app calls SQL functions (RPC) with narrow permissions. Tables are not accessed directly from the client. A single function, `puede_ver_evento`, is the one access rule for events; participation visibility has its own equivalent.
- **Append-only history.** Responses, interests and similar data are stored as new rows, and "latest per user" is read from the history.
- **Migrations:** 39 numbered, idempotent scripts (`fase1/01…39`) plus `esquema_completo.sql`, generated from a database with every script applied.

## Tests

`fase1/pruebas/` holds 19 SQL test files (registration, events, invitations, circle, permissions, organizer, feedback, visibility, participation, and more). `correr_pruebas.sh` builds a temporary local PostgreSQL database from the full schema, mocks Supabase auth, and runs them all. It never touches a real project.

```bash
cd fase1
./pruebas/correr_pruebas.sh                    # needs PostgreSQL 15+ installed locally
./pruebas/correr_pruebas.sh ../40_new.sql      # test a new script before adding it to the schema
```

## Running it yourself

You need Node 22.13+ and your own free Supabase project. This repo does not include credentials.

1. **Database:** in Supabase's SQL Editor, run `fase1/esquema_completo.sql` once on an empty project.
2. **Auth:** enable the Phone provider, turn **off** "Enable phone confirmations" (phone numbers are not verified in this proof of concept), and set the minimum password length to 6.
3. **Configure the app:** in `plataforma-web/`, copy `.env.example` to `.env` and fill in `EXPO_PUBLIC_SUPABASE_URL` and `EXPO_PUBLIC_SUPABASE_KEY` (the public anon/publishable key; the app refuses to start with a secret key).
4. **Run:**
   ```bash
   cd plataforma-web
   npm install
   npm run web      # http://localhost:8081
   ```

To test circles and invitations you need two users: open a second private window and create another account.

---

## Known limitations

I would not call this production-ready. Being explicit about that is part of the point:

- **No CI.** Tests and type checks run by hand. The agent once pushed a commit with a syntax error to `main` before the type check finished, and it deployed automatically.
- **No frontend tests, linter or formatter;** only the TypeScript compiler.
- **One environment.** SQL is applied directly to the live project; there is no staging and no versioned migration tool (Supabase CLI).
- **No data layer.** Screens call Supabase directly and cast the results; there are no generated types for the RPC functions.
- **Large components and a flat folder structure.** The biggest screens do too much.
- **`SECURITY DEFINER` almost everywhere.** It is deliberate (the functions are the access layer), but it deserves a dedicated review of access policies.
- **Phone numbers are not verified at sign-up,** so the app is only suitable for testing with people I know.

## What I would do next

Add CI (type check plus the SQL tests), linting and formatting; move to versioned migrations with a staging project; generate types from the database; split the largest screens; add an architecture decision log; and verify phone numbers at sign-up.

## License

[MIT](LICENSE) © 2026 Damián Camarasa.
