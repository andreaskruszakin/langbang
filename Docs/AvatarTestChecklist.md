# Avatar Flow QA Checklist

- Open the rendered avatar URL in Safari (copy from Xcode console) and confirm it loads without a 400 error.
- Toggle Airplane Mode (or disconnect Wi-Fi) and verify every `AvatarView` shows the white placeholder instead of a broken image.
- Upload a new profile photo, remain online, and confirm the avatar updates immediately in:
  - Leaderboard tab
  - Main tab bar profile icon
  - Profile screen header
  - Settings account section
- Terminate and relaunch the app; the new avatar should still be visible in all locations.
- Repeat upload while observing the Xcode console. Ensure the avatar loader logs host + status and that any fallback (to `/storage/v1/object/public/...`) eventually succeeds.

