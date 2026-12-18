/*
 * Copyright (C) 2014 Simon Busch <morphis@gravedo.de>
 * Copyright (C) 2016 Christophe Chapuis <chris.chapuis@gmail.com>
 * Copyright (C) 2026 Herman van Hazendonk <github.com@herrie.org>
 *
 * This program is free software: you can redistribute it and/or modify
 * it under the terms of the GNU General Public License as published by
 * the Free Software Foundation, either version 3 of the License, or
 * (at your option) any later version.
 *
 * This program is distributed in the hope that it will be useful,
 * but WITHOUT ANY WARRANTY; without even the implied warranty of
 * MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
 * GNU General Public License for more details.
 *
 * You should have received a copy of the GNU General Public License
 * along with this program.  If not, see <http://www.gnu.org/licenses/>
 */

import QtQuick 2.6

import LunaNext.Common 0.1
import LuneOS.System 1.0
import LuneOS.Service 1.0
import QtQuick.Controls 2.0
import QtQuick.Controls.LuneOS 2.0

BasePage {
    title: "Everything setup!"
    forwardButtonText: "Done!"

    // What to open once first use is over: neither can run while it does.
    // main.qml hands them to LunaAppManager when "Done!" is tapped.
    property alias restoreAfterSetup: restoreBox.checked
    property alias accountsAfterSetup: accountsBox.checked

    // Opt-ins under "Proprietary", saved as system preferences by main.qml when
    // "Done!" is tapped.
    property alias enableWidevine: widevineBox.checked
    property alias enableLegacyMojo: legacyMojoBox.checked
    property alias enableLegacyPdk: legacyPdkBox.checked
    property alias enableLegacyClassic: legacyClassicBox.checked

    AppLauncher {
        id: launcher
        clientName: "org.webosports.app.firstuse"
    }

    LunaService {
        id: service
        objectName: "finishedService"
        name: "org.webosports.app.firstuse"
        usePrivateBus: true
    }

    // Ticked by default, so the extras are offered on. The stored choices are
    // read so that running First Use again shows a box the owner turned off -
    // "Done!" saves every box, and without this it would turn it back on. Only
    // ever unticks: a box the owner unticked before the reply came stays off,
    // and a box left on is only cleared when the owner's stored choice was off.
    Component.onCompleted: service.call("luna://com.palm.systemservice/getPreferences",
                                        JSON.stringify({ keys: ["enableWidevineCdm", "enableLegacyMojo", "enableLegacyPdk",
                                                                "enableLegacyClassic"] }),
                                        storedChoices, function() { })

    function storedChoices(message) {
        var reply;
        try {
            reply = JSON.parse(message.payload);
        } catch (e) {
            return;
        }
        if (!reply || reply.returnValue !== true)
            return;
        if (reply.enableWidevineCdm === false)
            widevineBox.checked = false;
        if (reply.enableLegacyMojo === false)
            legacyMojoBox.checked = false;
        if (reply.enableLegacyPdk === false)
            legacyPdkBox.checked = false;
        if (reply.enableLegacyClassic === false)
            legacyClassicBox.checked = false;
    }

    // On a short screen (the Q25) the words and the accounts button do not
    // all fit above the page's buttons: they scroll.
    Flickable {
        id: flick
        objectName: "finishedFlick"
        anchors.fill: content
        contentWidth: width
        contentHeight: column.height
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        ScrollIndicator.vertical: ScrollIndicator { }

        Column {
            id: column
            width: flick.width
            spacing: Units.gu(1)

            Text {
                anchors.left: parent.left
                anchors.right: parent.right
                wrapMode: Text.Wrap
                text: "Your device is now fully configured and ready to be used."
                color: "white"
                font.pixelSize: FontUtils.sizeToPixels("medium")
            }

            Text {
                anchors.left: parent.left
                anchors.right: parent.right
                wrapMode: Text.Wrap
                text: "If you find any bugs please report them on <a href=\"https://github.com/webos-ports/luneos-testing/issues\">https://github.com/webos-ports/luneos-testing/issues</a> or if you want to support the development of LuneOS have a look at our Wiki <a href=\"http://webos-ports.org\">webos-ports.org</a>."
                color: "white"
                linkColor: "#4db2ff"
                font.pixelSize: FontUtils.sizeToPixels("medium")
                onLinkActivated: {
                    console.log("Link activated: " + link);
                    launcher.open(link);
                }
            }

            Item {
                anchors.left: parent.left
                anchors.right: parent.right
                height: Units.gu(2)
            }

            Text {
                anchors.left: parent.left
                anchors.right: parent.right
                wrapMode: Text.Wrap
                text: "Once you tap Done, open:"
                color: "white"
                font.pixelSize: FontUtils.sizeToPixels("medium")
            }

            ChoiceBox {
                id: restoreBox
                objectName: "restoreAfterSetup"
                anchors.left: parent.left
                anchors.right: parent.right
                text: "Backup, to restore my data"
            }

            ChoiceBox {
                id: accountsBox
                objectName: "accountsAfterSetup"
                anchors.left: parent.left
                anchors.right: parent.right
                text: "Accounts, to add e-mail, contacts and calendars"
            }

            Item {
                anchors.left: parent.left
                anchors.right: parent.right
                height: Units.gu(2)
            }

            Text {
                anchors.left: parent.left
                anchors.right: parent.right
                wrapMode: Text.Wrap
                text: "Or you can now start using your device right away and do both later. Enjoy it!"
                color: "white"
                font.pixelSize: FontUtils.sizeToPixels("medium")
            }

            Item {
                anchors.left: parent.left
                anchors.right: parent.right
                height: Units.gu(2)
            }

            // Proprietary, closed-source add-ons: ticked by default, each
            // downloaded when next online, never shipped by LuneOS.
            Text {
                anchors.left: parent.left
                anchors.right: parent.right
                wrapMode: Text.Wrap
                text: "Proprietary"
                color: "white"
                font.pixelSize: FontUtils.sizeToPixels("large")
            }

            Text {
                anchors.left: parent.left
                anchors.right: parent.right
                wrapMode: Text.Wrap
                text: "Optional closed-source extras, downloaded when you are next online, not part of LuneOS. Your use of them is subject to their makers' terms."
                color: "#cccccc"
                font.pixelSize: FontUtils.sizeToPixels("small")
            }

            ChoiceBox {
                id: widevineBox
                objectName: "enableWidevine"
                checked: true
                anchors.left: parent.left
                anchors.right: parent.right
                text: "Streaming DRM (Widevine) - Netflix, Prime Video and the like, on 64-bit ARM"
            }

            // mojo-framework-install (legacy-compat) watches enableLegacyMojo,
            // asks once more and downloads HP Palm's Mojo frameworks to
            // /var/lib/mojo-framework.
            ChoiceBox {
                id: legacyMojoBox
                objectName: "enableLegacyMojo"
                checked: true
                anchors.left: parent.left
                anchors.right: parent.right
                text: "Classic webOS apps (Mojo) - HP Palm's app frameworks, so apps made for webOS 1 and 2 run"
            }

            // pdk-install (pdk-luneos) watches enableLegacyPdk, asks once
            // more and downloads HP Palm's libraries and fonts with the rest
            // of the runtime to /var/lib/pdk.
            ChoiceBox {
                id: legacyPdkBox
                objectName: "enableLegacyPdk"
                checked: true
                anchors.left: parent.left
                anchors.right: parent.right
                text: "Legacy webOS games (PDK) - HP Palm's libraries and fonts, so games made for the Pre and the TouchPad run"
                // Classic runs on this runtime: without it, it is not offered.
                onCheckedChanged: if (!checked) legacyClassicBox.checked = false
            }

            // classic-install (pdk-luneos) watches enableLegacyClassic, asks
            // once more and installs Classic: MotionApps' engine and Palm
            // OS's ROM in a card of the PDK runtime, which it waits for.
            ChoiceBox {
                id: legacyClassicBox
                objectName: "enableLegacyClassic"
                checked: true
                enabled: legacyPdkBox.checked
                anchors.left: parent.left
                anchors.right: parent.right
                text: "Palm OS apps (Classic) - MotionApps' Classic and Palm OS, so apps made for Palm handhelds run; needs the legacy webOS games support"
            }
        }
    }
}
