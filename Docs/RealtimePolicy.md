# Realtime Policy

Realtime is disabled by default.

## When to use realtime
- The feature requires live collaboration or live updates that cannot tolerate polling.
- The product requirement explicitly calls out realtime behavior.

## Rules
- Do not add realtime to a feature unless the requirement is documented.
- If realtime is introduced, document the schema/table/filter in the relevant feature docs.
- Each subscription must have a clear teardown path.

## Current Status
- No feature relies on realtime.
- Realtime infrastructure exists but is unused by default.
