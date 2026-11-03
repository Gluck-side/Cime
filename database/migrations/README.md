# Migrations

`0001_initial.sql` is the baseline PostgreSQL schema for the API models. Apply it to an empty Supabase project using the Supabase CLI/database migration flow before connecting the backend. Keep future changes as ordered migrations; do not edit the baseline after production data exists. Tables enable and force RLS. The API database role can bypass RLS, so tenant filters in every service query remain mandatory.
