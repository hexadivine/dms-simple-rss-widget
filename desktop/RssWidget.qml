import QtQuick
import qs.Common
import qs.Widgets

Item {
    id: root

    // Injected by DMS DesktopPluginWrapper.
    property var pluginService: null
    property string pluginId: "dmsSimpleRssWidget"
    property bool editMode: false
    property real widgetWidth: 440
    property real widgetHeight: 560
    property real minWidth: 300
    property real minHeight: 260

    property var sources: []
    property var articles: []
    property bool loading: false
    property string statusText: "Starting…"
    property int refreshMinutes: 30
    property int requestGeneration: 0

    implicitWidth: widgetWidth
    implicitHeight: widgetHeight

    function loadSettings() {
        if (!pluginService) return;
        var saved = pluginService.loadPluginData(pluginId, "sources", []);
        sources = Array.isArray(saved) ? saved : [];
        var mins = parseInt(pluginService.loadPluginData(pluginId, "interval", 30));
        refreshMinutes = (!isNaN(mins) && mins > 0) ? mins : 30;
        fetchAll();
    }

    Connections {
        target: root.pluginService
        function onPluginDataChanged(changedPluginId) {
            if (changedPluginId === root.pluginId) root.loadSettings();
        }
    }

    Component.onCompleted: Qt.callLater(loadSettings)

    Timer {
        interval: Math.max(1, root.refreshMinutes) * 60000
        repeat: true
        running: root.sources.length > 0
        onTriggered: root.fetchAll()
    }

    function decodeEntities(value) {
        return String(value || "")
            .replace(/&#x([0-9a-f]+);/gi, function(_, h) { return String.fromCodePoint(parseInt(h, 16)); })
            .replace(/&#(\d+);/g, function(_, d) { return String.fromCodePoint(parseInt(d, 10)); })
            .replace(/&lt;/g, "<").replace(/&gt;/g, ">")
            .replace(/&quot;/g, '"').replace(/&apos;/g, "'")
            .replace(/&nbsp;/g, " ").replace(/&amp;/g, "&");
    }

    function rawTag(block, tag) {
        var escaped = tag.replace(":", "\\:");
        var match = new RegExp("<" + escaped + "(?:\\s[^>]*)?>([\\s\\S]*?)</" + escaped + "\\s*>", "i").exec(block);
        return match ? match[1] : "";
    }

    function attribute(block, tag, attr) {
        var re = new RegExp("<" + tag + "\\b[^>]*>", "gi");
        var match;
        while ((match = re.exec(block)) !== null) {
            var a = new RegExp("\\b" + attr + "\\s*=\\s*([\"'])(.*?)\\1", "i").exec(match[0]);
            if (a) return decodeEntities(a[2]);
        }
        return "";
    }

    function plainText(value) {
        var s = String(value || "").replace(/<!\[CDATA\[([\s\S]*?)\]\]>/g, "$1");
        s = decodeEntities(s).replace(/<(script|style)\b[^>]*>[\s\S]*?<\/\1>/gi, " ");
        s = s.replace(/<[^>]+>/g, " ").replace(/\s+/g, " ").trim();
        return s;
    }

    function firstImage(value) {
        var m = /<img\b[^>]*\bsrc\s*=\s*(["'])(.*?)\1/i.exec(value || "");
        return m ? decodeEntities(m[2]) : "";
    }

    function parseFeed(xml, source) {
        var output = [];
        var atom = /<feed\b/i.test(xml) && !/<rss\b/i.test(xml);
        var tag = atom ? "entry" : "item";
        var re = new RegExp("<" + tag + "(?:\\s[^>]*)?>([\\s\\S]*?)</" + tag + "\\s*>", "gi");
        var match;
        while ((match = re.exec(xml)) !== null && output.length < 30) {
            var block = match[0];
            var title = plainText(rawTag(block, "title")) || "(untitled)";
            var link = atom ? attribute(block, "link", "href") : plainText(rawTag(block, "link"));
            var desc = rawTag(block, "content:encoded") || rawTag(block, "description") || rawTag(block, "summary") || rawTag(block, "content");
            var image = attribute(block, "media:thumbnail", "url") || attribute(block, "enclosure", "url") || firstImage(desc);
            var summary = plainText(desc);
            if (summary.length > 220) summary = summary.substring(0, 217) + "…";
            var dateText = plainText(rawTag(block, "pubDate")) || plainText(rawTag(block, "published")) || plainText(rawTag(block, "updated")) || plainText(rawTag(block, "dc:date"));
            var timestamp = Date.parse(dateText);
            output.push({
                title: title,
                link: link,
                summary: summary,
                image: image,
                timestamp: isNaN(timestamp) ? 0 : timestamp,
                source: source.title || source.url
            });
        }
        return output;
    }

    function fetchOne(source, generation, callback) {
        var xhr = new XMLHttpRequest();
        xhr.onreadystatechange = function() {
            if (xhr.readyState !== XMLHttpRequest.DONE) return;
            if (generation !== root.requestGeneration) return;
            if (xhr.status >= 200 && xhr.status < 300) {
                try { callback(null, parseFeed(xhr.responseText, source)); }
                catch (error) { callback(String(error), []); }
            } else callback("HTTP " + xhr.status, []);
        };
        xhr.open("GET", source.url);
        xhr.setRequestHeader("Accept", "application/atom+xml, application/rss+xml, application/xml, text/xml, */*");
        xhr.send();
    }

    function fetchAll() {
        var list = sources.slice(0);
        var generation = ++requestGeneration;
        if (!list.length) {
            articles = [];
            loading = false;
            statusText = "Add feeds in plugin settings";
            return;
        }
        loading = true;
        statusText = "Fetching feeds…";
        var pending = list.length;
        var combined = [];
        var failures = 0;
        for (var i = 0; i < list.length; i++) {
            (function(source) {
                fetchOne(source, generation, function(error, entries) {
                    if (generation !== root.requestGeneration) return;
                    if (error) failures++;
                    else combined = combined.concat(entries);
                    pending--;
                    if (pending === 0) {
                        combined.sort(function(a, b) { return b.timestamp - a.timestamp; });
                        root.articles = combined.slice(0, 100);
                        root.loading = false;
                        root.statusText = "Updated " + Qt.formatTime(new Date(), "hh:mm") + (failures ? " · " + failures + " feed(s) failed" : "");
                    }
                });
            })(list[i]);
        }
    }

    function age(timestamp) {
        if (!timestamp) return "";
        var seconds = Math.max(0, Math.floor((Date.now() - timestamp) / 1000));
        if (seconds < 60) return "just now";
        if (seconds < 3600) return Math.floor(seconds / 60) + "m ago";
        if (seconds < 86400) return Math.floor(seconds / 3600) + "h ago";
        if (seconds < 2592000) return Math.floor(seconds / 86400) + "d ago";
        return Qt.formatDate(new Date(timestamp), "d MMM yyyy");
    }

    Rectangle {
        anchors.fill: parent
        radius: Theme.cornerRadius
        color: Theme.surfaceContainer
        border.width: root.editMode ? 2 : 1
        border.color: root.editMode ? Theme.primary : Theme.outline
        opacity: 0.97

        Column {
            anchors.fill: parent
            anchors.margins: Theme.spacingM
            spacing: Theme.spacingS

            Row {
                width: parent.width
                spacing: Theme.spacingS
                Column {
                    width: parent.width - refreshButton.width - Theme.spacingS
                    spacing: 2
                    StyledText {
                        text: "RSS Feeds"
                        color: Theme.surfaceText
                        font.pixelSize: Theme.fontSizeLarge
                        font.weight: Font.Bold
                    }
                    StyledText {
                        text: root.statusText
                        color: Theme.surfaceVariantText
                        font.pixelSize: Theme.fontSizeSmall
                        elide: Text.ElideRight
                    }
                }
                DankActionButton {
                    id: refreshButton
                    iconName: "refresh"
                    anchors.verticalCenter: parent.verticalCenter
                    onClicked: root.fetchAll()
                }
            }

            Rectangle { width: parent.width; height: 1; color: Theme.outline }

            Item {
                width: parent.width
                height: parent.height - 54
                ListView {
                    id: feedList
                    anchors.fill: parent
                    clip: true
                    spacing: Theme.spacingS
                    model: root.articles
                    boundsBehavior: Flickable.StopAtBounds
                    delegate: Rectangle {
                        width: feedList.width
                        height: Math.max(82, articleColumn.implicitHeight + Theme.spacingM * 2)
                        radius: Theme.cornerRadius
                        color: Theme.surfaceContainerHigh
                        Row {
                            anchors.fill: parent
                            anchors.margins: Theme.spacingS
                            spacing: Theme.spacingS
                            Item {
                                width: modelData.image ? 88 : 0
                                height: 68
                                visible: width > 0
                                Image {
                                    anchors.fill: parent
                                    source: modelData.image
                                    asynchronous: true
                                    cache: true
                                    fillMode: Image.PreserveAspectCrop
                                    sourceSize.width: 176
                                    sourceSize.height: 136
                                }
                            }
                            Column {
                                id: articleColumn
                                width: parent.width - (modelData.image ? 104 : 0)
                                spacing: 3
                                StyledText {
                                    width: parent.width
                                    text: modelData.title
                                    color: Theme.surfaceText
                                    font.pixelSize: Theme.fontSizeMedium
                                    font.weight: Font.DemiBold
                                    wrapMode: Text.Wrap
                                    maximumLineCount: 2
                                    elide: Text.ElideRight
                                }
                                StyledText {
                                    width: parent.width
                                    visible: modelData.summary.length > 0
                                    text: modelData.summary
                                    color: Theme.surfaceVariantText
                                    font.pixelSize: Theme.fontSizeSmall
                                    wrapMode: Text.Wrap
                                    maximumLineCount: 2
                                    elide: Text.ElideRight
                                }
                                StyledText {
                                    width: parent.width
                                    text: modelData.source + (modelData.timestamp ? " · " + root.age(modelData.timestamp) : "")
                                    color: Theme.primary
                                    font.pixelSize: Theme.fontSizeSmall
                                    elide: Text.ElideRight
                                }
                            }
                        }
                        MouseArea {
                            anchors.fill: parent
                            enabled: !root.editMode && !!modelData.link
                            cursorShape: Qt.PointingHandCursor
                            onClicked: Qt.openUrlExternally(modelData.link)
                        }
                    }
                }
                Column {
                    anchors.centerIn: parent
                    visible: root.articles.length === 0
                    spacing: Theme.spacingXS
                    StyledText {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: root.loading ? "Loading feeds…" : (root.sources.length ? "No articles available" : "No feeds configured")
                        color: Theme.surfaceVariantText
                        font.pixelSize: Theme.fontSizeMedium
                    }
                    StyledText {
                        anchors.horizontalCenter: parent.horizontalCenter
                        visible: !root.sources.length
                        text: "Add RSS sources in DMS plugin settings"
                        color: Theme.surfaceVariantText
                        font.pixelSize: Theme.fontSizeSmall
                    }
                }
            }
        }
    }
}
