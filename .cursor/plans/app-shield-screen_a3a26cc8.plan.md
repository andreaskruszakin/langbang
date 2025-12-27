---
name: app-shield-screen
overview: Add a custom shield screen shown whenever a blocked app is opened during an active habit block.
todos:
  - id: add-extension
    content: Create ManagedSettingsUI shield extension target
    status: completed
  - id: shield-view
    content: Build custom shield view with app + habit reason
    status: completed
  - id: context-plumb
    content: Store/read active habit/vision for shield text
    status: completed
  - id: config-hook
    content: Wire custom ShieldConfiguration for apps/categories
    status: completed
  - id: device-test
    content: "Verify on device: blocked apps show custom screen"
    status: completed
---

# App Shield Screen for Blocked Apps

1) Add Shield UI extension

- Create a ManagedSettingsUI extension (AppShield) to supply a custom ShieldConfiguration for all blocked apps/categories. Wire it into the existing FamilyControls/ManagedSettings setup.

2) Custom shield view

- Implement a simple, brand-aligned shield view that shows the blocked app name and a concise reason (e.g., “Blocked during your focus habit”). Include a close action to return to Tunnelvision.

3) Pipe habit/vision context

- When starting a block, store the active habit/vision display name (e.g., UserDefaults/AppGroup) so the shield UI can show “[HABIT] session”. Ensure the extension reads this value safely and falls back to a generic message.

4) Configuration hookup & testing

- Provide the custom ShieldConfiguration (applications/categories) from the extension for every blocked attempt. Test on device: start a habit with blocking, open a blocked app, verify the custom screen appears consistently.