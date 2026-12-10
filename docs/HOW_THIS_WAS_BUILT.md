# How this was built (with a coding agent)

Wemi is a proof of concept I built over about a week of focused work, pairing with Claude (Anthropic's coding agent) end to end: product definition, database, web app, tests and deployment. This page explains what the agent did, what I did, and where the result falls short.

## The product in one paragraph

Wemi helps people connect or reconnect through recreational activities in Buenos Aires and Barcelona. You build a small circle of contacts ("wemigos"), pick your interests, and the platform tells you, over WhatsApp, when someone in your circle shares your interest in an activity. People can also create their own events and invite others. The activity is the means; the relationship is the goal.

## Stack and shape

- **Web app:** Expo / React Native Web, TypeScript, deployed on Cloudflare Workers from `main`.
- **Backend:** Supabase (Postgres). Business rules live in SQL functions (RPC), not in the client.
- **Tests:** 19 SQL test files run against a local Postgres with a mocked Supabase auth layer.
- **Migrations:** numbered, idempotent SQL scripts (`fase1/01…39`) plus a generated `esquema_completo.sql`.

## What I did

- **Defined the problem and the product.** Who it is for, why a circle-based model, why WhatsApp first, and what the proof of concept must demonstrate.
- **Made the product and privacy decisions.** Examples: four event-visibility levels chosen by the creator (everyone on Wemi / friends of friends / my friends / invite only); each attendee can then restrict who sees their participation, never wider than the event's scope; the organizer always sees who is coming; attendees are told that their phone number becomes visible to the people who can see them.
- **Designed the post-event flow.** Organizer closes the event, asks for feedback over WhatsApp, attendees rate once, and can then invite people they met to connect.
- **Tested every change on my phone, in production, and sent the agent screenshots.** Most UI iterations came from that loop: compact button layout, a modal to invite friends, showing shared interests in the circle list, and moving from large event cards to a summary card plus a detail screen after comparing against another app's pattern.
- **Set priorities and cut scope.** Decided what ships now and what waits.
- **Reviewed trade-offs the agent raised** and chose between them (for example, how much of a participant's data an organizer should see).

## What the agent did

- **Wrote the implementation:** schema, SQL functions, the React Native screens, and the migration scripts.
- **Wrote the tests,** including privacy and visibility cases, and kept them passing as rules changed.
- **Applied migrations** to the Supabase project, regenerated the full schema and updated the READMEs.
- **Found and fixed problems along the way,** such as a date test that failed after 21:00 Argentina time because of a UTC offset, and an access rule that had to be refactored once participation visibility was added.
- **Proposed options and trade-offs** before building anything large or hard to undo.

## How I kept control of quality

- Small, reviewable steps: one change, one migration, one commit.
- Every database change goes through a local test run before it touches the real project.
- Rules that protect people (who can see an event, who can see that you are going) are enforced in the database, so a client bug cannot bypass them.
- The commit history shows the agent as co-author.

## Where it falls short (known limitations)

I would not call this production-ready. Being explicit about that is part of the point:

- No CI. Tests and type checks run by hand. The agent once pushed a commit with a syntax error to `main` before the check finished, and it deployed automatically.
- No frontend tests, linter or formatter; only the TypeScript compiler.
- One environment. SQL is applied directly to the live project; there is no staging and no versioned migration tool (Supabase CLI).
- Screens call Supabase directly and cast results; there is no data layer or generated types for the RPC functions.
- Some components are too large, and the folder structure is flat.
- Most functions are `SECURITY DEFINER`. That is deliberate, but it deserves a dedicated review of access policies.

## What I would do next

Add CI (type check plus the SQL tests), linting and formatting, move to versioned migrations with a staging project, generate types from the database, split the largest screens, and write an architecture decision log.

## What I took from it

Working with an agent shifted my time from writing code to defining rules, reviewing outcomes and testing in the real environment. The agent is fast and thorough when the rules are explicit. It needs a person to decide what the product should do, what must never happen to a user's data, and when something is good enough to ship.
