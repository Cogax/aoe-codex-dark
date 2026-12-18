# Codex Dark for Agent of Empires

This [native theme](https://github.com/agent-of-empires/agent-of-empires/blob/main/docs/guides/configuration.md#theme) changes colors and syntax highlighting. Your fonts and layout stay the same.

Save [codex-dark.toml](codex-dark.toml) in the folder shown by `aoe theme dir`. On macOS or Linux, run this command to install or replace the theme.

```sh
(
	dir="$(aoe theme dir)" && test -n "$dir" && mkdir -p "$dir" && cd "$dir" &&
	test ! -d codex-dark.toml && tmp="$(mktemp .codex-dark.XXXXXX)" &&
	trap 'rm -f "$tmp"' EXIT &&
	curl -fsSL https://raw.githubusercontent.com/Cogax/aoe-codex-dark/main/codex-dark.toml -o "$tmp" &&
	mv -f "$tmp" codex-dark.toml
)
```

Select **codex-dark** in **Settings**. If you used the [previous release](https://github.com/Cogax/aoe-codex-dark/releases/tag/v1.1.1), disable its browser style or open the standard dashboard instead of the styled Mac app.

To uninstall, select another theme and delete `codex-dark.toml`.
