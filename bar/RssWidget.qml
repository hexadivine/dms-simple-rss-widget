import QtQuick
import qs.Common
import qs.Widgets
import qs.Services
import qs.Modules.Plugins

PluginComponent {
    id: root

    // ---- settings (reactive, written by RssSettings.qml) ----
    property var sources: pluginData.sources || []
    property int intervalMinutes: Math.max(1, parseInt(pluginData.interval) || 30)
    property string sourcesKey: JSON.stringify(sources)

    // ---- state ----
    property var items: []
    property bool loading: false
    property string statusText: ""
    property int fetchToken: 0

    popoutWidth: 460
    popoutHeight: 620

    onSourcesKeyChanged: fetchAll()
    Component.onCompleted: Qt.callLater(fetchAll)

    Timer {
        interval: root.intervalMinutes * 60 * 1000
        repeat: true
        running: root.sources.length > 0
        onTriggered: root.fetchAll()
    }

    // =====================================================
    //  Fetching & parsing
    // =====================================================
    function fetchAll() {
        var list = root.sources;
        if (!list || list.length === 0) {
            root.items = [];
            root.loading = false;
            root.statusText = "No feeds configured";
            return;
        }
        var token = ++root.fetchToken;
        var pending = list.length;
        var results = [];
        var errors = 0;
        root.loading = true;
        root.statusText = "Loading…";

        function done(err, arr) {
            if (token !== root.fetchToken) return;
            if (err) errors++; else results = results.concat(arr);
            pending--;
            if (pending > 0) return;
            results.sort(function (a, b) { return b.ts - a.ts; });
            root.items = results.slice(0, 100);
            root.loading = false;
            var t = new Date();
            root.statusText = "Updated " + Qt.formatTime(t, "hh:mm")
                + (errors > 0 ? " · " + errors + " failed" : "");
        }

        for (var i = 0; i < list.length; i++)
            fetchFeed(list[i], done);
    }

    function fetchFeed(src, cb) {
        var xhr = new XMLHttpRequest();
        xhr.onreadystatechange = function () {
            if (xhr.readyState !== XMLHttpRequest.DONE) return;
            if (xhr.status >= 200 && xhr.status < 300) {
                try {
                    cb(null, parseFeed(xhr.responseText, src));
                } catch (e) {
                    cb(String(e));
                }
            } else {
                cb("HTTP " + xhr.status);
            }
        };
        xhr.open("GET", src.url);
        xhr.setRequestHeader("Accept", "application/rss+xml, application/atom+xml, application/xml, text/xml, */*");
        xhr.send();
    }

    function decodeEntities(s) {
        return s.replace(/&#x([0-9a-f]+);/gi, function (m, h) { return String.fromCharCode(parseInt(h, 16)); })
                .replace(/&#(\d+);/g, function (m, d) { return String.fromCharCode(parseInt(d, 10)); })
                .replace(/&lt;/g, "<").replace(/&gt;/g, ">")
                .replace(/&quot;/g, "\"").replace(/&apos;/g, "'")
                .replace(/&nbsp;/g, " ").replace(/&amp;/g, "&");
    }

    // unwrap CDATA or decode entities
    function textOf(raw) {
        if (!raw) return "";
        if (raw.indexOf("<![CDATA[") !== -1)
            return raw.replace(/<!\[CDATA\[([\s\S]*?)\]\]>/g, "$1").trim();
        return decodeEntities(raw).trim();
    }

    function stripHtml(html) {
        var s = html.replace(/<(script|style)[\s\S]*?<\/\1>/gi, "")
                    .replace(/<[^>]+>/g, " ");
        return decodeEntities(s).replace(/\s+/g, " ").trim();
    }

    function tagRaw(block, name) {
        var m = new RegExp("<" + name + "(?:\\s[^>]*)?>([\\s\\S]*?)</" + name + ">", "i").exec(block);
        return m ? m[1] : "";
    }

    function attrOf(block, tag, attr, filter) {
        var re = new RegExp("<" + tag + "\\b[^>]*>", "gi");
        var m;
        while ((m = re.exec(block)) !== null) {
            if (filter && !filter.test(m[0])) continue;
            var a = new RegExp("\\b" + attr + "\\s*=\\s*[\"']([^\"']+)[\"']", "i").exec(m[0]);
            if (a) return decodeEntities(a[1]);
        }
        return "";
    }

    function firstImg(html) {
        var m = /<img\b[^>]*?\bsrc\s*=\s*["']([^"']+)["']/i.exec(html);
        return m ? decodeEntities(m[1]) : "";
    }

    function parseFeed(xml, src) {
        var out = [];
        var isAtom = /<feed\b/i.test(xml) && !/<rss\b/i.test(xml);
        var itemTag = isAtom ? "entry" : "item";
        var re = new RegExp("<" + itemTag + "[\\s>][\\s\\S]*?</" + itemTag + ">", "gi");
        var blocks = xml.match(re) || [];

        for (var i = 0; i < blocks.length && i < 25; i++) {
            var b = blocks[i];
            var title = stripHtml(textOf(tagRaw(b, "title"))) || "(untitled)";

            var link = "";
            if (isAtom) {
                link = attrOf(b, "link", "href", /rel\s*=\s*["']alternate["']/i) || attrOf(b, "link", "href");
            } else {
                link = textOf(tagRaw(b, "link")) || attrOf(b, "link", "href");
            }

            var descHtml = textOf(tagRaw(b, "content:encoded"))
                        || textOf(tagRaw(b, "description"))
                        || textOf(tagRaw(b, "summary"))
                        || textOf(tagRaw(b, "content"));
            if (descHtml.indexOf("<") === -1 && descHtml.indexOf("&lt;") !== -1)
                descHtml = decodeEntities(descHtml);

            var image = attrOf(b, "media:thumbnail", "url")
                     || attrOf(b, "media:content", "url", /medium\s*=\s*["']image["']|type\s*=\s*["']image/i)
                     || attrOf(b, "enclosure", "url", /type\s*=\s*["']image/i)
                     || attrOf(b, "itunes:image", "href")
                     || firstImg(descHtml);

            var summary = stripHtml(descHtml);
            if (summary.length > 180) summary = summary.substring(0, 177) + "…";

            var dateStr = textOf(tagRaw(b, "pubDate")) || textOf(tagRaw(b, "published"))
                       || textOf(tagRaw(b, "updated")) || textOf(tagRaw(b, "dc:date"));
            var ts = Date.parse(dateStr);
            if (isNaN(ts)) ts = 0;

            out.push({
                title: title,
                link: link,
                summary: summary,
                image: image,
                ts: ts,
                source: src.title || src.url
            });
        }
        return out;
    }

    function timeAgo(ts) {
        if (!ts) return "";
        var s = Math.floor((Date.now() - ts) / 1000);
        if (s < 60) return "just now";
        if (s < 3600) return Math.floor(s / 60) + "m ago";
        if (s < 86400) return Math.floor(s / 3600) + "h ago";
        if (s < 86400 * 30) return Math.floor(s / 86400) + "d ago";
        return Qt.formatDate(new Date(ts), "d MMM yyyy");
    }

    // =====================================================
    //  Bar pills
    // =====================================================
    horizontalBarPill: Component {
        Row {
            spacing: Theme.spacingXS
            DankIcon {
                name: "rss_feed"
                size: Theme.iconSize - 6
                color: root.loading ? Theme.surfaceVariantText : Theme.primary
                anchors.verticalCenter: parent.verticalCenter
            }
            StyledText {
                text: root.items.length > 0 ? root.items.length.toString() : ""
                visible: text !== ""
                font.pixelSize: Theme.fontSizeSmall
                color: Theme.surfaceText
                anchors.verticalCenter: parent.verticalCenter
            }
        }
    }

    verticalBarPill: Component {
        Column {
            spacing: Theme.spacingXS
            DankIcon {
                name: "rss_feed"
                size: Theme.iconSize - 6
                color: root.loading ? Theme.surfaceVariantText : Theme.primary
                anchors.horizontalCenter: parent.horizontalCenter
            }
        }
    }

    // =====================================================
    //  Popout: classic list (image left, text right)
    // =====================================================
    popoutContent: Component {
        Item {
            implicitWidth: root.popoutWidth
            implicitHeight: root.popoutHeight

            // header
            Item {
                id: header
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.margins: Theme.spacingM
                height: 44

                Column {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    StyledText {
                        text: "RSS Feeds"
                        font.pixelSize: Theme.fontSizeLarge
                        font.weight: Font.Bold
                        color: Theme.surfaceText
                    }
                    StyledText {
                        text: root.statusText
                        font.pixelSize: Theme.fontSizeSmall
                        color: Theme.surfaceVariantText
                    }
                }

                DankActionButton {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    iconName: "refresh"
                    onClicked: root.fetchAll()
                }
            }

            StyledText {
                anchors.centerIn: parent
                visible: root.items.length === 0 && !root.loading
                text: root.sources.length === 0
                      ? "No feeds yet.\nAdd some in the plugin settings."
                      : "Nothing to show."
                horizontalAlignment: Text.AlignHCenter
                color: Theme.surfaceVariantText
                font.pixelSize: Theme.fontSizeMedium
            }

            ListView {
                id: list
                anchors.top: header.bottom
                anchors.bottom: parent.bottom
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.margins: Theme.spacingM
                anchors.topMargin: Theme.spacingS
                clip: true
                spacing: Theme.spacingS
                model: root.items
                boundsBehavior: Flickable.StopAtBounds

                delegate: Rectangle {
                    id: card
                    width: list.width
                    height: Math.max(thumb.height, textCol.implicitHeight) + Theme.spacingM * 2
                    radius: Theme.cornerRadius
                    color: mouse.containsMouse ? Theme.surfaceContainerHighest : Theme.surfaceContainerHigh

                    MouseArea {
                        id: mouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: if (modelData.link) Qt.openUrlExternally(modelData.link)
                    }

                    // image on the left (only if it exists)
                    Item {
                        id: thumb
                        readonly property bool shown: modelData.image !== "" && img.status !== Image.Error
                        anchors.left: parent.left
                        anchors.top: parent.top
                        anchors.margins: Theme.spacingM
                        width: shown ? 96 : 0
                        height: shown ? 72 : 0
                        visible: shown

                        Image {
                            id: img
                            anchors.fill: parent
                            source: modelData.image
                            asynchronous: true
                            fillMode: Image.PreserveAspectCrop
                            sourceSize.width: 192
                            sourceSize.height: 144
                        }
                    }

                    // text on the right
                    Column {
                        id: textCol
                        anchors.left: thumb.right
                        anchors.leftMargin: thumb.shown ? Theme.spacingM : 0
                        anchors.right: parent.right
                        anchors.rightMargin: Theme.spacingM
                        anchors.top: parent.top
                        anchors.topMargin: Theme.spacingM
                        spacing: 2

                        StyledText {
                            width: parent.width
                            text: modelData.title
                            font.pixelSize: Theme.fontSizeMedium
                            font.weight: Font.DemiBold
                            color: Theme.surfaceText
                            wrapMode: Text.Wrap
                            maximumLineCount: 2
                            elide: Text.ElideRight
                        }
                        StyledText {
                            width: parent.width
                            visible: text !== ""
                            text: modelData.summary
                            font.pixelSize: Theme.fontSizeSmall
                            color: Theme.surfaceVariantText
                            wrapMode: Text.Wrap
                            maximumLineCount: 2
                            elide: Text.ElideRight
                        }
                        StyledText {
                            width: parent.width
                            text: modelData.source + (modelData.ts ? "  •  " + root.timeAgo(modelData.ts) : "")
                            font.pixelSize: Theme.fontSizeSmall - 1
                            color: Theme.primary
                            elide: Text.ElideRight
                        }
                    }
                }
            }
        }
    }
}
