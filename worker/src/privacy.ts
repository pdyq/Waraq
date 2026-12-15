export const PRIVACY_HTML = `<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>Waraq Privacy Policy</title>
<style>
  body { font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, sans-serif;
         max-width: 720px; margin: 40px auto; padding: 0 20px; line-height: 1.55;
         color: #231f20; background: #fffdf7; }
  h1 { font-size: 1.6rem; }
  h2 { font-size: 1.15rem; margin-top: 1.8rem; }
  li { margin: 0.35rem 0; }
  a { color: #1a56a8; }
</style>
</head>
<body>
<h1>Waraq Privacy Policy</h1>
<p><em>Last updated: 15 December 2026</em></p>
<p>Waraq is a mushaf-first Quran reader. The app does not require an account and does not include analytics, advertising, crash reporting or tracking SDKs.</p>
<h2>What the app stores on your device</h2>
<ul>
  <li>Your settings (theme, reciter, editions, language, reading position) in a local SQLite database.</li>
  <li>Content you choose to download (translations, tafsir, recitations) in the app's private storage.</li>
  <li>Cached API responses and the bundled Quranic Arabic Corpus morphology.</li>
</ul>
<p>This data stays on your device and is not transmitted to the developer. You can remove it by clearing the app's storage or uninstalling the app.</p>
<h2>Network requests</h2>
<ul>
  <li>Waraq fetches Quran content (translations, tafsir, word-by-word data, recitation audio and chapter metadata) from the Quran Foundation Content API through a proxy operated by the Waraq project. As with any HTTPS request, the proxy and Quran Foundation receive the requested URL and standard connection information such as your IP address. They do not receive your reading position, settings or downloads.</li>
  <li>No personal information, contacts, location, identifiers or usage analytics are collected or shared by the app.</li>
</ul>
<h2>Permissions</h2>
<ul>
  <li>Internet: to load content and audio.</li>
  <li>Notifications (Android 13+): to show playback controls for recitation. Waraq asks the first time you start playback and never uses notifications for anything else.</li>
  <li>Audio playback in the background: so recitation can continue while the screen is off or another app is open.</li>
</ul>
<h2>Children's privacy</h2>
<p>Waraq does not knowingly collect personal information from anyone, including children.</p>
<h2>Changes and contact</h2>
<p>Updates to this policy will be published at this address. Questions can be opened at <a href="https://github.com/pdyq/Waraq/issues">github.com/pdyq/Waraq/issues</a>.</p>
</body>
</html>`;
