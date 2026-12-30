# CHATIFY Project Mode

CHATIFY is a student project workspace with group conversations, task capture, decisions, catch-up, progress, and file sharing.

## Run CHATIFY locally

1. Install Node.js 20 or newer.
2. From this folder run `npm run dev` for the Next.js app, or `npm run local` for the standalone demo.
3. Open the URL printed by Next.js, usually `http://localhost:3000`. The standalone demo is at `http://localhost:3000/chatify.html`.

The local preview has separate demo identities: Jamie is the default. To test a second account in another tab, open `http://localhost:3000/chatify.html?user=alex`. Group changes and messages persist in browser storage and sync between tabs. Invite code `DESIGN25` joins the seeded Design Futures group. Small shared files are stored in this browser.

The Next.js home route redirects to `/cloud`.

## Supabase setup

1. Create a Supabase project.
2. For a fresh database, run [`supabase/schema.sql`](supabase/schema.sql). For an existing database, run the migrations in `supabase/migrations` in filename order. Test migrations on a test project before production.
3. Set `NEXT_PUBLIC_SUPABASE_URL` and `NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY` in `.env.local` from the project’s Connect panel. Never put a service-role key in this browser app.
4. In Supabase Auth, create two test users (or use the app’s sign-up form). If email confirmation is enabled, confirm both addresses before signing in.
5. Open `/cloud`, sign in as the first user, create a group, and copy its invite code. Sign in as the second user and join with that code.

Groups, messages, tasks, decisions, and file metadata are protected by row level security. Uploaded files use the private `project-files` Storage bucket.

## Deployment and rollback

CHATIFY is a Next.js application and can be deployed from this folder with the Vercel CLI. Run `npm run build` first. Add `NEXT_PUBLIC_SUPABASE_URL` and `NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY` to the Vercel project’s Production environment variables before deploying. Do not upload `.env.local` or add a service-role key.

Use `npx vercel` to sign in and link this folder, then verify a preview deployment. After checking sign-in, group creation and joining, private contact messaging, tasks, and file uploads, use `npx vercel --prod` to deploy. Set the production site URL in Supabase Auth’s site URL and redirect URL settings.

To roll back application code, promote or redeploy the last known-good Vercel deployment. Database migrations should use a new corrective migration; rolling back app code does not reverse database changes. Keep Supabase backups enabled before production migrations.
Deployment trigger
