# DMS Simple RSS Feed Widget

A desktop-layer RSS/Atom reader for DankMaterialShell (DMS). It is a **desktop plugin**, not a DankBar pill/popout. The widget can be moved and resized using DMS desktop edit mode.

## Features

- RSS and Atom feed support
- Add feeds with a title and URL in plugin settings
- Remove configured feeds
- Automatic refresh interval (1–1440 minutes)
- Manual refresh button
- Article title, summary, source, age and thumbnail when supplied by the feed
- Opens an article in the default browser when clicked
- DMS theme integration

## Install

```bash
mkdir -p ~/.config/DankMaterialShell/plugins
unzip dms-simple-rss-feed-widget.zip
cp -r dms-simple-rss-feed-widget ~/.config/DankMaterialShell/plugins/
```

If you extracted the ZIP in the current directory, run:

```bash
cp -r dms-simple-rss-feed-widget ~/.config/DankMaterialShell/plugins/
```

The final directory must be:

```text
~/.config/DankMaterialShell/plugins/dms-simple-rss-feed-widget/
```

Then open **DMS Settings → Plugins**, scan for plugins if needed, and enable **Simple RSS Feed Widget**. Open the desktop widget edit mode using DMS's desktop edit control; the widget can then be moved and resized. Add feed URLs under the plugin's settings page.

Restart DMS if it does not appear after scanning:

```bash
dms restart
```

## Notes

- This plugin uses the DMS desktop-plugin contract: `type: "desktop"`, `capabilities: ["desktop-widget"]`, and a plain QML `Item` with the injected `pluginService`, `pluginId`, `editMode`, `widgetWidth`, and `widgetHeight` properties.
- Feed servers must permit requests from the local shell. Some feeds may block cross-origin requests or require a proxy; those feeds will show as failed.
- The widget uses a lightweight XML parser suitable for common RSS 2.0 and Atom feeds. It is not a full validating XML parser.
