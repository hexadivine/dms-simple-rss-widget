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
        var s = PluginService.loadPluginData(pluginId, "sources", []);
        root.sources = Array.isArray(s) ? s : [];
        root.interval = parseInt(PluginService.loadPluginData(pluginId, "interval", 30)) || 30;
    }

    function saveSources(arr) {
        root.sources = arr;
        PluginService.savePluginData(pluginId, "sources", arr);
    }

    Component.onCompleted: reload()

    // simple themed text input
    component Field: Rectangle {
        id: field
        property alias text: input.text
        property string placeholder: ""
        property alias validator: input.validator
        signal committed()

        height: 40
        radius: Theme.cornerRadius
        color: Theme.surfaceContainerHigh
        border.width: input.activeFocus ? 2 : 1
        border.color: input.activeFocus ? Theme.primary : Theme.outline

        TextInput {
            id: input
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
            onEditingFinished: field.committed()
        }
        StyledText {
            anchors.left: parent.left
            anchors.leftMargin: Theme.spacingM
            anchors.verticalCenter: parent.verticalCenter
            visible: input.text === "" && !input.activeFocus
            text: field.placeholder
            color: Theme.surfaceVariantText
            font.pixelSize: Theme.fontSizeMedium
        }
    }

    Column {
        width: parent.width
        spacing: Theme.spacingL

        // ---------- interval ----------
        Column {
            width: parent.width
            spacing: Theme.spacingXS
            StyledText {
                text: "Refresh interval (minutes)"
                font.pixelSize: Theme.fontSizeMedium
                font.weight: Font.DemiBold
                color: Theme.surfaceText
            }
            StyledText {
                width: parent.width
                text: "How often feeds are fetched again."
                font.pixelSize: Theme.fontSizeSmall
                color: Theme.surfaceVariantText
                wrapMode: Text.Wrap
            }
            Field {
                id: intervalField
                width: 140
                placeholder: "30"
                text: root.interval.toString()
                validator: IntValidator { bottom: 1; top: 1440 }
                onCommitted: {
                    var v = parseInt(text);
                    if (isNaN(v) || v < 1) v = 30;
                    root.interval = v;
                    text = v.toString();
                    PluginService.savePluginData(root.pluginId, "interval", v);
                }
            }
        }

        // ---------- add source ----------
        Column {
            width: parent.width
            spacing: Theme.spacingS
            StyledText {
                text: "Add RSS source"
                font.pixelSize: Theme.fontSizeMedium
                font.weight: Font.DemiBold
                color: Theme.surfaceText
            }
            Field {
                id: titleField
                width: parent.width
                placeholder: "Title (e.g. Hacker News)"
            }
            Field {
                id: urlField
                width: parent.width
                placeholder: "Feed URL (https://…)"
                onCommitted: addBtn.add()
            }
            DankButton {
                id: addBtn
                text: "Add"
                iconName: "add"
                function add() {
                    var url = urlField.text.trim();
                    var title = titleField.text.trim();
                    if (url === "") return;
                    if (!/^https?:\/\//i.test(url)) url = "https://" + url;
                    if (title === "") title = url.replace(/^https?:\/\//i, "").split("/")[0];
                    var arr = root.sources.slice();
                    arr.push({ title: title, url: url });
                    root.saveSources(arr);
                    titleField.text = "";
                    urlField.text = "";
                }
                onClicked: add()
            }
        }

        // ---------- source list ----------
        Column {
            width: parent.width
            spacing: Theme.spacingS

            StyledText {
                text: "Sources (" + root.sources.length + ")"
                font.pixelSize: Theme.fontSizeMedium
                font.weight: Font.DemiBold
                color: Theme.surfaceText
            }
            StyledText {
                visible: root.sources.length === 0
                text: "No sources added yet."
                font.pixelSize: Theme.fontSizeSmall
                color: Theme.surfaceVariantText
            }

            Repeater {
                model: root.sources
                delegate: Rectangle {
                    width: parent.width
                    height: 56
                    radius: Theme.cornerRadius
                    color: Theme.surfaceContainerHigh

                    Column {
                        anchors.left: parent.left
                        anchors.leftMargin: Theme.spacingM
                        anchors.right: removeBtn.left
                        anchors.rightMargin: Theme.spacingS
                        anchors.verticalCenter: parent.verticalCenter
                        StyledText {
                            width: parent.width
                            text: modelData.title
                            font.pixelSize: Theme.fontSizeMedium
                            font.weight: Font.DemiBold
                            color: Theme.surfaceText
                            elide: Text.ElideRight
                        }
                        StyledText {
                            width: parent.width
                            text: modelData.url
                            font.pixelSize: Theme.fontSizeSmall
                            color: Theme.surfaceVariantText
                            elide: Text.ElideMiddle
                        }
                    }

                    DankActionButton {
                        id: removeBtn
                        anchors.right: parent.right
                        anchors.rightMargin: Theme.spacingS
                        anchors.verticalCenter: parent.verticalCenter
                        iconName: "delete"
                        onClicked: {
                            var arr = root.sources.slice();
                            arr.splice(index, 1);
                            root.saveSources(arr);
                        }
                    }
                }
            }
        }
    }
}
