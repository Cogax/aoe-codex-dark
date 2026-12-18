# Codex Dark for Agent of Empires

A dark theme for [Agent of Empires](https://github.com/agent-of-empires/agent-of-empires). The macOS app uses system fonts, a darker sidebar, and a centered chat with a rounded composer. Code uses a monospace font. The dashboard still honors your font choice.

![Layout preview with sample projects and a fictional chat](preview.png)

## Install the full theme on macOS

Use a Mac with the Xcode Command Line Tools and a running [Agent of Empires 1.29.0](https://github.com/agent-of-empires/agent-of-empires/releases/tag/v1.29.0) dashboard. The app uses the local token login from `aoe url` on `127.0.0.1` or `localhost`. Keep the service running. If you already use the Mac app, save your draft and quit the app first.

```sh
(set -o pipefail && curl -fsSL https://raw.githubusercontent.com/Cogax/aoe-codex-dark/v1.1.0/install.sh | /bin/bash)
```

The [installer](install.sh) verifies the downloaded files, builds and signs the app locally, and selects **codex-dark** across profiles. It checks the palette and stylesheet in the dashboard before it opens `~/Applications/Agent of Empires.app`. Drag the app to the Dock to pin it.

The app reads the login URL at launch and uses a temporary browser session. Press **Command-R** to reconnect. Save your work before quitting. Quitting clears local drafts. The layout applies in this app while **codex-dark** is selected. You do not need a browser extension or a separate font download.

Run the same command to reinstall. The installer keeps the existing app icon and saves the previous app under `~/Library/Application Support/AoE Codex Dark/Backups`. It refuses to overwrite a different app or an edited palette.

To inspect the files first, extract the [release ZIP](https://github.com/Cogax/aoe-codex-dark/releases/download/v1.1.0/aoe-codex-dark-v1.1.0.zip) and run `bash install.sh --local` inside the folder.

## Install the palette without the app

On the machine that runs the dashboard, put [codex-dark.toml](https://github.com/Cogax/aoe-codex-dark/releases/download/v1.1.0/codex-dark.toml) in the directory shown by `aoe theme dir`. Keep the filename unchanged. Check that `aoe theme list` shows **codex-dark** under **Custom themes**. Select it in **Settings**.

The palette sets colors in the terminal UI and dashboard. The themes folder does not load CSS.

## Add the layout to a browser

For a regular browser, install the palette on the server first. Then follow these steps on each device where you use the dashboard.

1. Install [Stylus](https://github.com/openstyles/stylus).
2. Open the [browser stylesheet](https://raw.githubusercontent.com/Cogax/aoe-codex-dark/v1.1.0/codex-dark.user.css) and choose **Install style**.
3. Reload the dashboard. Open a structured chat to check the rounded composer and message bubbles.

The [browser stylesheet](codex-dark.user.css) targets `http://127.0.0.1:8080/` and `http://localhost:8080/`. For another host or port, edit the `url-prefix` entries in the style. Use the dashboard address with its trailing slash. Leave out login tokens, query strings, and fragments.

If your desktop wrapper loads custom CSS, give it [codex-dark.css](codex-dark.css) and restrict it to your dashboard. Dashboard updates can change the layout. The preview uses sample data.

## Remove the theme

1. Select another theme in **Settings**.
2. Quit the Mac app and move it to the Trash, or remove the browser style.
3. Delete only `codex-dark.toml` from the directory shown by `aoe theme dir`.

## Test the installer

On macOS, run `python3 tests/install.py`. The test starts a disposable dashboard on a separate local port under a temporary home directory.
