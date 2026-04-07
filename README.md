# mirror

your ai already sees what you see.

a tiny menubar AI chat that captures your screen with every message. no upload button. no drag. no `image 3`. just ask, and it sees.

## install

download the latest [`Mirror.dmg`](https://github.com/owizdom/usemirror/releases/latest), open it, drag `Mirror.app` to `/Applications`, and launch it.

first run: right-click `Mirror.app` → **Open** (because it's not signed with an Apple developer account yet — only need to do this once).

requires macOS 14+. Apple silicon + intel.

## what it does

- press `⇧⌘M` from anywhere → tiny chat window pops up next to your cursor
- type a question (or hit `Cmd+Enter`) → mirror captures the current screen and sends it with your message
- claude streams a response back, including code blocks
- press `⇧⌘⏎` from anywhere → captures your screen and pastes it into whatever AI chat you have focused (cursor, claude.ai, chatgpt, anywhere)
- 100% local capture. your screen never leaves your machine without your ask. no backend, no telemetry.

## bring your own key

mirror uses your own anthropic API key, stored in your mac keychain. it never touches a Mirror server (there isn't one). pay anthropic directly.

[get an api key →](https://console.anthropic.com/settings/keys)

models supported: claude sonnet 4.6, claude opus 4.6, claude haiku 4.5.

## build from source

```bash
git clone https://github.com/owizdom/usemirror.git
cd mirror
bash scripts/build-app.sh        # produces dist/Mirror.app
bash scripts/build-dmg.sh        # produces dist/Mirror.dmg
```

requires Xcode 15+ and Swift 6.

## license

MIT
