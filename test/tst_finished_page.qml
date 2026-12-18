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
 * The last step's proprietary choices start out ticked, and a stored choice
 * only ever unticks one - so running First Use again still shows a box the
 * owner turned off, and "Done!" does not turn it back on. Against test/imports'
 * LunaService, which lets the test answer as systemservice would. Run with
 * test/run-tests.sh.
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
            compare(calls[0].args.keys.sort(),
                    ["enableLegacyClassic", "enableLegacyMojo", "enableLegacyPdk", "enableWidevineCdm"]);
            luna.reply(calls[0], reply);
        }

        function test_onUntilTheStoredChoicesSayOtherwise() {
            verify(page.enableWidevine);
            verify(page.enableLegacyMojo);
            verify(page.enableLegacyPdk);
            verify(page.enableLegacyClassic);
        }

        function test_aStoredOffClassicUnticksItAlone() {
            answer({ returnValue: true, enableLegacyClassic: false });
            verify(!page.enableLegacyClassic, "Classic, turned off before, is ticked");
            verify(page.enableLegacyPdk, "the PDK runtime, not stored, was unticked");
        }

        // Classic runs on the PDK runtime.
        function test_classicGoesWithThePdkRuntime() {
            var box = findChild(page, "enableLegacyClassic");
            verify(box !== null && box.enabled);
            page.enableLegacyPdk = false;
            verify(!page.enableLegacyClassic, "Classic stayed ticked without the PDK runtime");
            verify(!box.enabled, "Classic can be ticked without the PDK runtime");
            page.enableLegacyPdk = true;
            verify(box.enabled);
            verify(!page.enableLegacyClassic, "Classic ticked itself");
        }

        function test_aStoredOffChoiceUnticks() {
            answer({ returnValue: true, enableWidevineCdm: false, enableLegacyPdk: false });
            verify(!page.enableWidevine, "Widevine, turned off before, is ticked");
            verify(page.enableLegacyMojo, "the classic apps, not stored, were unticked");
            verify(!page.enableLegacyPdk, "the PDK runtime, turned off before, is ticked");
            verify(!page.enableLegacyClassic, "Classic is ticked without the PDK runtime");
        }

        function test_aStoredOnChoiceStaysOn() {
            answer({ returnValue: true, enableWidevineCdm: true, enableLegacyMojo: true, enableLegacyPdk: true });
            verify(page.enableWidevine);
            verify(page.enableLegacyMojo);
            verify(page.enableLegacyPdk);
        }

        function test_aBoxUntickedBeforeTheReplyStaysUnticked() {
            page.enableLegacyMojo = false;
            answer({ returnValue: true, enableLegacyMojo: true });
            verify(!page.enableLegacyMojo, "the reply reticked what the owner unticked");
        }

        function test_aFailedReplyChangesNothing() {
            answer({ returnValue: false, errorText: "no" });
            verify(page.enableWidevine);
            verify(page.enableLegacyMojo);
            verify(page.enableLegacyPdk);
            luna.calls = [];
        }
    }
}
