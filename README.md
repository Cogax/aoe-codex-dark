# Codex Dark for Agent of Empires

A dark theme for [Agent of Empires](https://github.com/agent-of-empires/agent-of-empires). The palette sets the colors in the terminal UI and dashboard. The optional stylesheet adds system fonts, a darker sidebar, and a centered chat with a rounded composer.

![Layout preview with sample projects and a fictional chat](preview.png)

## Install the palette

1. On the machine that runs the dashboard, download and extract the [theme ZIP](https://github.com/Cogax/aoe-codex-dark/releases/download/v1.0.0/aoe-codex-dark-v1.0.0.zip).
2. Open a terminal in the extracted folder. On macOS or Linux, run the following commands.

   ```sh
   (
     set -e
     themes="$(aoe theme dir)"
     test -n "$themes"
     mkdir -p "$themes"
     if test -e "$themes/codex-dark.toml" || test -L "$themes/codex-dark.toml"; then
       echo "Kept the existing codex-dark.toml"
     else
       cp -n codex-dark.toml "$themes/"
     fi
     aoe theme list
   )
   ```

   The copy skips an existing file. To install by hand, put [codex-dark.toml](codex-dark.toml) in the folder shown by `aoe theme dir`. Keep the filename unchanged.

3. Check that `codex-dark` appears under **Custom themes**. Open **Settings** and select **codex-dark** in the theme picker.

The palette applies across profiles on that installation. You can stop here if you only use the terminal UI.

## Add the dashboard layout

Install the stylesheet on each device where you view the dashboard. The rules apply only while **codex-dark** is selected.

1. Install [Stylus](https://github.com/openstyles/stylus) in your browser.
2. Open the [browser stylesheet](https://raw.githubusercontent.com/Cogax/aoe-codex-dark/v1.0.0/codex-dark.user.css) and choose **Install style**.
3. Reload the dashboard. Open a structured chat to check the rounded composer and message bubbles.

The [browser stylesheet](codex-dark.user.css) targets `http://127.0.0.1:8080/` and `http://localhost:8080/`. For another host or port, edit the `url-prefix` entries in the style. Use the dashboard address with its trailing slash. Leave out login tokens, query strings, and fragments.

If your desktop wrapper loads custom CSS, give it [codex-dark.css](codex-dark.css) and restrict it to your dashboard. The themes folder only loads the palette. The bundle contains no launcher or login code.

The stylesheet targets [version 1.29.0](https://github.com/agent-of-empires/agent-of-empires/releases/tag/v1.29.0). Dashboard updates can change the layout. The preview uses sample data.

## Remove the theme

1. Select another theme in **Settings**.
2. Remove the browser style or disable the stylesheet in your wrapper.
3. If you installed the palette, delete only `codex-dark.toml` from the folder shown by `aoe theme dir`.
