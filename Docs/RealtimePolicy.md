# Realtime Policy

Realtime is **not used** in the current app.

## Rules
- Do not add realtime unless the product requirement explicitly calls for it.
- If introduced, document the schema/table/filter and teardown behavior in the relevant feature doc.
- Keep subscriptions scoped to a screen’s lifetime and always clean up.

## Current Status
- No feature relies on realtime.
- Supabase client is configured for standard REST/RPC usage only.
