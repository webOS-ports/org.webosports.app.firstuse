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
import "../qml/js/TimeFormat.js" as TimeFormat

/*
 * The 12/24-hour clock: the time zone step shows and keeps the format that is
 * stored, and the locale step sets the new locale's own format only when the
 * locale changes. Against test/imports' LunaService, which lets the test
 * answer as systemservice would. Run with test/run-tests.sh.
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
        id: timeZoneComponent
        TimeZonePage { }
    }

    Component {
        id: localeComponent
        LocalePage { }
    }

    TestCase {
        name: "TimeFormat"
        when: windowShown

        readonly property string getUri: "luna://com.palm.systemservice/getPreferences"
        readonly property string setUri: "luna://com.palm.systemservice/setPreferences"

        property var page: null
        property var luna: null

        function cleanup() {
            pageStack.clear(StackView.Immediate);
        }

        // Opens the time zone step and answers its getPreferences with prefs.
        function openTimeZone(prefs) {
            page = pageStack.push(timeZoneComponent, {}, StackView.Immediate);
            verify(page !== null, "the page did not load");
            luna = findChild(page, "timeZoneService");
            verify(luna !== null);
            var gets = luna.callsTo(getUri);
            verify(gets.length > 0, "the stored preferences were not read");
            var reply = { returnValue: true };
            for (var k in prefs)
                reply[k] = prefs[k];
            luna.reply(gets[gets.length - 1], reply);
        }

        function timeFormatsSet() {
            return luna.callsTo(setUri).filter(function(c) { return c.args.timeFormat !== undefined; })
                                       .map(function(c) { return c.args.timeFormat; });
        }

        function test_theLocalesOwnFormat() {
            compare(TimeFormat.forLocale("en", "us"), "HH12");
            compare(TimeFormat.forLocale("de", "de"), "HH24");
            compare(TimeFormat.forLocale("nl", "NL"), "HH24");
        }

        function test_a24HourChoiceIsKeptUnderAnAmericanLocale() {
            // What the second run in the emulator found: HH24 stored, en_US,
            // and the switch came back at 12H.
            openTimeZone({ locale: { languageCode: "en", countryCode: "us" }, timeFormat: "HH24" });
            compare(page.timeFormat, "HH24");
            compare(page.currentTimeFormat, "HH24");
            verify(findChild(page, "timeFormatSwitch").checked, "the switch does not show 24H");
            compare(timeFormatsSet().indexOf("HH12"), -1, "the stored 24H was replaced");
        }

        function test_a12HourChoiceIsKeptUnderAGermanLocale() {
            openTimeZone({ locale: { languageCode: "de", countryCode: "de" }, timeFormat: "HH12" });
            compare(page.timeFormat, "HH12");
            verify(!findChild(page, "timeFormatSwitch").checked, "the switch does not show 12H");
            compare(timeFormatsSet().indexOf("HH24"), -1, "the stored 12H was replaced");
        }

        function test_withoutAStoredFormatTheLocalesOwn() {
            openTimeZone({ locale: { languageCode: "de", countryCode: "de" } });
            compare(page.timeFormat, "HH24");
            verify(findChild(page, "timeFormatSwitch").checked);
        }

        function test_anUnknownStoredFormatGivesTheLocalesOwn() {
            openTimeZone({ locale: { languageCode: "en", countryCode: "us" }, timeFormat: "bogus" });
            compare(page.timeFormat, "HH12");
            verify(!findChild(page, "timeFormatSwitch").checked);
        }

        function openLocale(current) {
            page = pageStack.push(localeComponent, {}, StackView.Immediate);
            verify(page !== null, "the page did not load");
            luna = findChild(page, "localeService");
            verify(luna !== null);
            page.currentLocale = current;
        }

        function test_aNewLocaleBringsItsOwnFormat() {
            openLocale({ languageCode: "en", countryCode: "us" });
            page.applySelectedLocale("de", "de", "Germany");
            var sets = luna.callsTo(setUri);
            compare(sets.length, 1);
            compare(sets[0].args.locale.languageCode, "de");
            compare(sets[0].args.timeFormat, "HH24");

            openLocale({ languageCode: "de", countryCode: "de" });
            page.applySelectedLocale("en", "us", "United States");
            compare(luna.callsTo(setUri)[0].args.timeFormat, "HH12");
        }

        function test_theSameLocaleAgainKeepsTheChosenFormat() {
            openLocale({ languageCode: "en", countryCode: "us" });
            page.applySelectedLocale("en", "us", "United States");
            var sets = luna.callsTo(setUri);
            compare(sets.length, 1);
            compare(sets[0].args.locale.countryCode, "us");
            compare(sets[0].args.timeFormat, undefined, "the format was reset for the same locale");
        }
    }
}
