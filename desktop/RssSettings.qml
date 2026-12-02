import QtQuick
import qs.Common
import qs.Widgets
import qs.Services
import qs.Modules.Plugins

PluginSettings {
    id: root
    pluginId: "dmsSimpleRssWidget"

    property var sources: []
    property int interval: 30

    function reload() {
        var saved = PluginService.loadPluginData(pluginId, "sources", []);
        sources = Array.isArray(saved) ? saved : [];
        var value = parseInt(PluginService.loadPluginData(pluginId, "interval", 30));
        interval = (!isNaN(value) && value > 0) ? value : 30;
    }

    function saveSources(value) {
        sources = value;
        PluginService.savePluginData(pluginId, "sources", value);
    }

    Component.onCompleted: reload()

    component InputField: Rectangle {
        id: field
        property alias text: edit.text
        property string placeholder: ""
        property bool numeric: false
        signal committed()
        implicitHeight: 42
        radius: Theme.cornerRadius
        color: Theme.surfaceContainerHigh
        border.width: edit.activeFocus ? 2 : 1
        border.color: edit.activeFocus ? Theme.primary : Theme.outline

        TextInput {
            id: edit
            anchors.fill: parent
            anchors.leftMargin: Theme.spacingM
            anchors.rightMargin: Theme.spacingM
            verticalAlignment: TextInput.AlignVCenter
            color: Theme.surfaceText
            selectionColor: Theme.primary
            font.pixelSize: Theme.fontSizeMedium
            clip: true
            selectByMouse: true
            onAccepted: field.committed()
        }
        StyledText {
            anchors.left: parent.left
            anchors.leftMargin: Theme.spacingM
            anchors.verticalCenter: parent.verticalCenter
            visible: edit.text.length === 0 && !edit.activeFocus
            text: field.placeholder
            color: Theme.surfaceVariantText
            font.pixelSize: Theme.fontSizeMedium
        }
    }

    Column {
        width: parent.width
        spacing: Theme.spacingL

        Column {
            width: parent.width
            spacing: Theme.spacingXS
            StyledText {
                text: "Refresh interval (minutes)"
                color: Theme.surfaceText
                font.pixelSize: Theme.fontSizeMedium
                font.weight: Font.DemiBold
            }
            StyledText {
                width: parent.width
                text: "How often the widget checks your feeds."
                color: Theme.surfaceVariantText
                font.pixelSize: Theme.fontSizeSmall
                wrapMode: Text.Wrap
            }
            InputField {
                width: 150
                numeric: true
                text: root.interval.toString()
                placeholder: "30"
                onCommitted: {
                    var v = parseInt(text);
                    if (isNaN(v) || v < 1 || v > 1440) v = 30;
                    root.interval = v;
                    text = v.toString();
                    PluginService.savePluginData(root.pluginId, "interval", v);
                }
            }
        }

        Column {
            width: parent.width
            spacing: Theme.spacingS
            StyledText {
                text: "Add RSS source"
                color: Theme.surfaceText
                font.pixelSize: Theme.fontSizeMedium
                font.weight: Font.DemiBold
            }
            InputField { id: titleField; width: parent.width; placeholder: "Title (e.g. Hacker News)" }
            InputField {
                id: urlField
                width: parent.width
                placeholder: "Feed URL (https://...)"
                onCommitted: addSource()
            }
            DankButton {
                text: "Add feed"
                iconName: "add"
                onClicked: addSource()
                function addSource() {
                    var url = urlField.text.trim();
                    var title = titleField.text.trim();
                    if (!url.length) return;
                    if (!/^https?:\/\//i.test(url)) url = "https://" + url;
                    if (!title.length) title = url.replace(/^https?:\/\//i, "").split("/")[0];
                    var next = root.sources.slice(0);
                    next.push({ title: title, url: url });
                    root.saveSources(next);
                    titleField.text = "";
                    urlField.text = "";
                }
            }
        }

        Column {
            width: parent.width
            spacing: Theme.spacingS
            StyledText {
                text: "Configured feeds (" + root.sources.length + ")"
                color: Theme.surfaceText
                font.pixelSize: Theme.fontSizeMedium
                font.weight: Font.DemiBold
            }
            StyledText {
                visible: root.sources.length === 0
                text: "No feeds added yet."
                color: Theme.surfaceVariantText
                font.pixelSize: Theme.fontSizeSmall
            }
            Repeater {
                model: root.sources
                delegate: Rectangle {
                    width: parent.width
                    height: 58
                    radius: Theme.cornerRadius
                    color: Theme.surfaceContainerHigh
                    Row {
                        anchors.fill: parent
                        anchors.leftMargin: Theme.spacingM
                        anchors.rightMargin: Theme.spacingS
                        spacing: Theme.spacingS
                        Column {
                            width: parent.width - removeButton.width - Theme.spacingS
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 2
                            StyledText {
                                width: parent.width
                                text: modelData.title || "Untitled feed"
                                color: Theme.surfaceText
                                font.pixelSize: Theme.fontSizeMedium
                                elide: Text.ElideRight
                            }
                            StyledText {
                                width: parent.width
                                text: modelData.url || ""
                                color: Theme.surfaceVariantText
                                font.pixelSize: Theme.fontSizeSmall
                                elide: Text.ElideMiddle
                            }
                        }
                        DankActionButton {
                            id: removeButton
                            anchors.verticalCenter: parent.verticalCenter
                            iconName: "delete"
                            onClicked: {
                                var next = root.sources.slice(0);
                                next.splice(index, 1);
                                root.saveSources(next);
                            }
                        }
                    }
                }
            }
        }
    }
}
