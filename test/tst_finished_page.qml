/*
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

import QtQuick
import QtQuick.Controls
import QtTest

import "../qml"

/*
 * The last step's proprietary choices start out as stored, so that running
 * First Use again shows them and "Done!" does not turn them off. Against
 * test/imports' LunaService, which lets the test answer as systemservice
 * would. Run with test/run-tests.sh.
 */
Item {
    id: root
    width: 480
    height: 800

    StackView {
        id: pageStack
        anchors.fill: parent
        pushEnter: null
        pushExit: null
        popEnter: null
        popExit: null
        function next() { }
        function back() { }
    }

    Component {
        id: pageComponent
        FinishedPage { }
    }

    TestCase {
        name: "FinishedPage"
        when: windowShown

        readonly property string getUri: "luna://com.palm.systemservice/getPreferences"

        property var page: null
        property var luna: null

        function init() {
            page = pageStack.push(pageComponent, {}, StackView.Immediate);
            verify(page !== null, "the page did not load");
            luna = findChild(page, "finishedService");
            verify(luna !== null);
        }

        function cleanup() {
            pageStack.clear(StackView.Immediate);
        }

        function answer(reply) {
            var calls = luna.callsTo(getUri);
            compare(calls.length, 1, "the stored choices were not asked for");
            compare(calls[0].args.keys.sort(), ["enableLegacyMojo", "enableLegacyPdk", "enableWidevineCdm"]);
            luna.reply(calls[0], reply);
        }

        function test_offUntilTheStoredChoicesSayOtherwise() {
            verify(!page.enableWidevine);
            verify(!page.enableLegacyMojo);
            verify(!page.enableLegacyPdk);
        }

        function test_storedChoicesAreTicked() {
            answer({ returnValue: true, enableWidevineCdm: true, enableLegacyPdk: true });
            verify(page.enableWidevine, "Widevine, chosen before, is unticked");
            verify(!page.enableLegacyMojo);
            verify(page.enableLegacyPdk, "the PDK runtime, chosen before, is unticked");
        }

        function test_storedOffStaysOff() {
            answer({ returnValue: true, enableWidevineCdm: false, enableLegacyMojo: false, enableLegacyPdk: false });
            verify(!page.enableWidevine);
            verify(!page.enableLegacyMojo);
            verify(!page.enableLegacyPdk);
        }

        function test_aBoxTickedBeforeTheReplyStaysTicked() {
            page.enableLegacyMojo = true;
            answer({ returnValue: true, enableLegacyMojo: false });
            verify(page.enableLegacyMojo, "the reply unticked what the owner ticked");
        }

        function test_aFailedReplyChangesNothing() {
            answer({ returnValue: false, errorText: "no" });
            verify(!page.enableWidevine);
            luna.calls = [];
        }
    }
}
