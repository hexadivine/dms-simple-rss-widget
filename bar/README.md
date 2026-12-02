# dms-simple-rss-bar-plugin

Simple RSS/Atom reader bar widget for DankMaterialShell.

## Install
```bash
mkdir -p ~/.config/DankMaterialShell/plugins
cp -r dms-simple-rss-bar-plugin ~/.config/DankMaterialShell/plugins/
dms restart        # or restart the shell
```
Then: DMS Settings → Plugins → enable **Simple RSS Widget**, and add it to your DankBar.

## Usage
- Plugin settings: add sources (title + URL), remove them with the trash button, set the refresh interval (minutes).
- Click the bar icon to open the feed list: thumbnail on the left (only if the item has one), title / summary / source on the right. Click an item to open it in the browser. Refresh button fetches immediately.
- Supports RSS 2.0 and Atom. Thumbnails come from media:thumbnail, media:content, enclosure, itunes:image, or the first <img> in the item body.
