/*
* Copyright (C) 2014 Simon Busch <morphis@gravedo.de>
* Copyright (C) 2015-2016 Herman van Hazendonk <github.com@herrie.org>
* Copyright (C) 2016 Christophe Chapuis <chris.chapuis@gmail.com>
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
*You should have received a copy of the GNU General Public License
* along with this program.  If not, see <http://www.gnu.org/licenses/>
*/

import QtQuick 2.6
import QtQuick.Controls 2.0

import QtQuick.Controls.LuneOS 2.0
import LunaNext.Common 0.1
import LuneOS.Service 1.0
import firstuse 1.0
import QtQml 2.2
import "js/GlobalState.js" as GlobalState
import "js/TimeFormat.js" as TimeFormat


BasePage {
    id: root
    title: "Select your Timezone"
    forwardButtonText: "Next"
    keyboardFocusItem: filterTextField

    property variant currentTimezone: null
    property string currentRegionCountry: ""
    property string currentTimeFormat: ""
    property string currentLocaleCountry: ""
    property string currentLocaleLanguage: ""

    property int currentTimezoneIndex: -1
    property int currentDifference: -1
    property int currentTimezoneIndexPreferredTemp: -1
    property int currentTimezoneIndexPreferred: -1
    property int currentTimezoneIndexPreferredOffset: -1
    property int finalIndex: -1
    property string timeFormat: "HH12"

    signal tzUpdated;
    onCurrentTimeFormatChanged: tzUpdated();

    LunaService {
        id: service
        objectName: "timeZoneService"
        name: "org.webosports.app.firstuse"
        usePrivateBus: true
    }

    //The page instance is cached by main.qml, so refresh whenever it becomes active:
    //the user may have gone back and selected a different country in the meantime.
    StackView.onStatusChanged: {
        if (root.StackView.status === StackView.Active) {
            refresh();
        }
        tzUpdated();
    }

    function refresh() {
        service.call("luna://com.palm.systemservice/getPreferences", JSON.stringify({
                                              keys: ["region", "timeZone", "timeFormat", "locale"]
                                          }), getPreferencesSuccess,
                           getPreferencesFailure)
    }

    function fetchAvailableTimezonesSuccess (message) {
                var response = JSON.parse(message.payload)

                //Reset the selection state, the page can be shown again with a different country selected
                currentTimezoneIndex = -1
                currentTimezoneIndexPreferred = -1
                currentTimezoneIndexPreferredOffset = -1
                currentTimezoneIndexPreferredTemp = -1
                currentDifference = -1
                finalIndex = -1

                //Without a SIM we have no MCC info, so the offset based logic can't be used
                var hasMccOffset = GlobalState.mccOffsetFromUTC !== -1
                var preferredIndexes = []

                timezoneModel.clear()
                if (response.timeZone && response.timeZone.length > 0) {
                    for (var n = 0; n < response.timeZone.length; n++) {
                        var timezone = response.timeZone[n]

                        //luna-sysservice repacks the timezone list and delivers "supportDST" (OSE naming)
                        //instead of "supportsDST", and drops fields that are empty. Undefined members
                        //poison the ListModel roles, so make sure every member has a defined value.
                        var supportsDST = timezone.supportsDST !== undefined ? timezone.supportsDST
                                                                             : (timezone.supportDST !== undefined ? timezone.supportDST : 0)

                        if (currentRegionCountry === timezone.CountryCode) {
                            currentTimezoneIndex = n
                            //For countries with multiple timezones, we need to have the preferred one
                            if(timezone.preferred) {
                                preferredIndexes.push(n)
                                //Sometimes we have multiple preferred timezones per country, we need to make sure to pick the one with the right offset based on mcc
                                if(hasMccOffset) {
                                    if(timezone.offsetFromUTC === GlobalState.mccOffsetFromUTC) {
                                        currentTimezoneIndexPreferredOffset = n
                                    }
                                    //Otherwise just use the zone with the smallest offset difference compared to the current MCC
                                    else {
                                        var difference = Math.abs(timezone.offsetFromUTC-GlobalState.mccOffsetFromUTC)
                                        if(currentDifference === -1 || difference < currentDifference){
                                            currentDifference = difference
                                            currentTimezoneIndexPreferredTemp = n
                                        }
                                    }
                                }
                            }
                        }

                        //Get the current date/time
                        var utcTime = new Date()

                        //Check if DST is being applied currently
                        var inDST = isDST(new Date()) && supportsDST

                        //In case DST is applied we need to adjust for 1 hr
                        var dstCorrection = inDST ? supportsDST * 60 : 0

                        //We need to correct for DST in the offset we receive from our timezone table
                        var dstDifferenceTemp = timezone.offsetFromUTC + dstCorrection

                        //Calculate the difference in hours and minutes, indicate if we're in DST.
                        var dstDifference
                        var dstOffset = ""
                        if(inDST){
                            dstDifference = ((timezone.offsetFromUTC+dstCorrection).toString().substring(0,1) === "-" ? Math.floor((timezone.offsetFromUTC+dstCorrection).toString().substring(1)/60) + ":" +((timezone.offsetFromUTC+dstCorrection).toString().substring(1)%60+"00").substring(0,2): Math.floor((timezone.offsetFromUTC+dstCorrection).toString()/60) + ":" +((timezone.offsetFromUTC+dstCorrection).toString()%60+"00").substring(0,2) )
                            dstOffset = "(DST +1:00)"
                        } else {
                            dstDifference = timezone.offsetFromUTC.toString().substring(0,1) === "-" ? Math.floor(timezone.offsetFromUTC.toString().substring(1)/60) + ":" +(timezone.offsetFromUTC.toString().substring(1)%60+"00").substring(0,2): Math.floor(timezone.offsetFromUTC.toString()/60) + ":" +(timezone.offsetFromUTC.toString()%60+"00").substring(0,2)
							dstOffset = ""
                        }

                        //Calculate the local time in a specific timezone, adjusted for DST etc, based on the current time.
                        //utcTime.setUTCMinutes(utcTime.getUTCMinutes()+new Date().getTimezoneOffset()+dstDifferenceTemp);

                        function isDST(t) { //t is the date object to check, returns true if daylight saving time is in effect.
                            var jan = new Date(t.getFullYear(),0,1);
                            var jul = new Date(t.getFullYear(),6,1);
                            return Math.min(jan.getTimezoneOffset(),jul.getTimezoneOffset()) === t.getTimezoneOffset();
                        }

                        //Add each timezone to the model

                        timezoneModel.append({
                                               timezoneCity: timezone.City ? timezone.City : "",
                                               timezoneDescription: timezone.Description ? timezone.Description : "",
                                               timezoneCountryCode: timezone.CountryCode ? timezone.CountryCode : "",
                                               timezoneCountry: timezone.Country ? timezone.Country : "",
                                               timezoneSupportsDST: supportsDST,
                                               timezoneZoneID: timezone.ZoneID,
                                               timezoneOffsetFromUTC: timezone.offsetFromUTC,
                                               timezoneOffsetSign: timezone.offsetFromUTC.toString().substring(0,1) === "-" ? "-" : "+",
                                               timezoneOffsetHours: dstDifference,
                                               timezoneOffsetDST: dstOffset,
                                               timezonePreferred: timezone.preferred ? timezone.preferred : false,
                                               timezoneoffsetAdjustedTime: utcTime,
                                               timezoneDSTCorrection: dstCorrection
                                           })
                    }

                    //Without MCC info we can't tell which of the preferred zones is the right one,
                    //take the middle one so we don't end up at the far edge of a large country
                    if(preferredIndexes.length > 0) {
                        currentTimezoneIndexPreferred = preferredIndexes[Math.floor(preferredIndexes.length / 2)]
                    }

                    //Take the closest match based on both country and mcc offset
                    if(currentTimezoneIndexPreferredOffset !== -1) {
                        finalIndex = currentTimezoneIndexPreferredOffset
                    }
                    //Otherwise find closest "preferred" based on mcc
                    else if(currentTimezoneIndexPreferredTemp !== -1) {
                        finalIndex = currentTimezoneIndexPreferredTemp
                    }
                    //Take any preferred that's available
                    else if(currentTimezoneIndexPreferred !== -1) {
                        finalIndex = currentTimezoneIndexPreferred
                    }
                    //Otherwise just the country one (for countries with a single one)
                    else {
                        finalIndex = currentTimezoneIndex
                    }

                    if(finalIndex !== -1) {
                        //Use the model entry so we get the normalized values from above
                        var timezone2 = timezoneModel.get(finalIndex)

                        //Update our local copy right away: syncWithFilter() below highlights the row matching
                        //currentTimezone, and the setPreferences round trip only completes later
                        currentTimezone = {
                            "City": timezone2.timezoneCity,
                            "Description": timezone2.timezoneDescription,
                            "CountryCode": timezone2.timezoneCountryCode
                        }

                        //Make sure to save the settings right away.
                        applySelectedTimezone(timezone2.timezoneCity, timezone2.timezoneDescription, timezone2.timezoneCountryCode, timezone2.timezoneCountry, timezone2.timezoneSupportsDST, timezone2.timezoneZoneID, timezone2.timezoneOffsetFromUTC, timezone2.timezonePreferred)
                        applySelectedTimeFormat(timeFormat)
                    }
                }

                //Make sure we select the right one in the list
                filteredTimezoneModel.syncWithFilter();
            }
    function fetchAvailableTimezonesFailure (message) {
        console.log("Unable to fetch timezones")
            }


    function getPreferencesSuccess(message) {

        var response = JSON.parse(message.payload)

        if (response.region !== undefined && response.region.countryCode !== undefined) {
            currentRegionCountry = response.region.countryCode.toUpperCase()
        }

        if (response.timeZone !== undefined) {
            currentTimezone = response.timeZone
        }

        //currently stored timeFormat
        if (response.timeFormat !== undefined) {
            currentTimeFormat = response.timeFormat
        }
        if (response.locale !== undefined && response.locale.countryCode !== undefined) {
            currentLocaleCountry = response.locale.countryCode.toUpperCase()
        }
        if (response.locale !== undefined && response.locale.languageCode !== undefined) {
            currentLocaleLanguage = response.locale.languageCode
        }

        //Keep the format that is stored: the owner may have chosen it, here on an
        //earlier run or in Settings. The locale page stores the locale's default
        //whenever the locale is changed, so a new locale still brings its own format.
        //Only without a usable stored one do we fall back to the locale's default.
        if (currentTimeFormat === "HH12" || currentTimeFormat === "HH24") {
            timeFormat = currentTimeFormat
        } else {
            timeFormat = TimeFormat.forLocale(currentLocaleLanguage, currentLocaleCountry)
            currentTimeFormat = timeFormat
        }


        // now we can fetch all possible values and setup our model
        service.call("luna://com.palm.systemservice/getPreferenceValues", JSON.stringify({
                                                      key: "timeZone"
                                                  }), fetchAvailableTimezonesSuccess, fetchAvailableTimezonesFailure)

    }

    function getPreferencesFailure(message) {
        console.log("No regions found")
    }

    function setPreferencesSuccess (request) {
        console.log("Setting timeZone succeeded")
        currentTimezone = request.timeZone;
        Date.timeZoneUpdated();
        tzUpdated();
    }

    function setPreferencesFailure (message) {
        console.log("Setting timeZone failed")
            }


    function applySelectedTimezone(timezoneCity, timezoneDescription, timezoneCountryCode, timezoneCountry, timezoneSupportsDST, timezoneZoneID, timezoneOffsetFromUTC, timezonePreferred) {
        var request = {
            timeZone: {
                "City": timezoneCity,
                "Description": timezoneDescription,
                "CountryCode": timezoneCountryCode,
                "Country": timezoneCountry,
                "supportsDST": timezoneSupportsDST,
                "ZoneID": timezoneZoneID,
                "offsetFromUTC": timezoneOffsetFromUTC,
                "preferred": true
            }
        }
        service.call("luna://com.palm.systemservice/setPreferences", JSON.stringify(request), function () {setPreferencesSuccess(request);}, setPreferencesFailure)

    }

    function setTimeFormatSuccess (message) {
        console.log("Setting timeFormat succeeded")
            }

    function setTimeFormatFailure (message) {
        console.log("Setting timeFormat failed")
            }

    function applySelectedTimeFormat(timeFormat) {
        var request = {
            "timeFormat": timeFormat
            }

        service.call("luna://com.palm.systemservice/setPreferences", JSON.stringify(request), setTimeFormatSuccess, setTimeFormatFailure)

    }

    ListModel {
        id: timezoneModel
    }

    ListModel {
        id: filteredTimezoneModel

        property string filter: filterTextField.text
        onFilterChanged: syncWithFilter();

        function syncWithFilter() {
            filteredTimezoneModel.clear()
            var index = -1;
            var filterLowered = filter.toLowerCase();
            for( var i = 0; i < timezoneModel.count; ++i ) {
                var timezoneItem = timezoneModel.get(i);
                if( filterLowered.length === 0 ||
                        timezoneItem.timezoneCountry.toLowerCase().indexOf(filterLowered) >= 0 ||
                        timezoneItem.timezoneCity.toLowerCase().indexOf(filterLowered) >= 0 )
                {
                    filteredTimezoneModel.append(timezoneItem);
                    if ( currentTimezone
                       &&(currentTimezone.City === timezoneItem.timezoneCity)
                       &&(currentTimezone.Description === timezoneItem.timezoneDescription)
                       &&(currentTimezone.CountryCode === timezoneItem.timezoneCountryCode) )
                    {
                        index = filteredTimezoneModel.count - 1;
                    }
                }
            }
            // A search down to one zone picks it: there is nothing left to
            // choose between, and Next would otherwise keep the old one
            if (filterLowered.length > 0 && filteredTimezoneModel.count === 1) {
                var only = filteredTimezoneModel.get(0);
                index = 0;
                if (!currentTimezone
                        || currentTimezone.City !== only.timezoneCity
                        || currentTimezone.Description !== only.timezoneDescription
                        || currentTimezone.CountryCode !== only.timezoneCountryCode)
                    applySelectedTimezone(only.timezoneCity, only.timezoneDescription, only.timezoneCountryCode,
                                          only.timezoneCountry, only.timezoneSupportsDST, only.timezoneZoneID,
                                          only.timezoneOffsetFromUTC, only.timezonePreferred)
            }
            timezoneList.currentIndex = index
            timezoneList.positionViewAtIndex(index, ListView.Center)

        }
    }



    Column {
        id: column
        anchors.fill: content
        spacing: Units.gu(2)

        // The time format switch sits beside the filter field instead of on a
        // row of its own, so that on a short screen such as the Q25's the list
        // keeps room for more than one time zone.
        Item {
            id: filterRow
            width: parent.width
            height: Math.max(filterTextField.height, timeFormatSwitch.height)

            TextField {
                id: filterTextField
                objectName: "filterTextField"
                placeholderText: "Filter list..."
                // A filter, not prose: no words offered for it. On a hardware keyboard
                // the candidate bar was the whole panel, and it covered Back and Next.
                inputMethodHints: Qt.ImhNoPredictiveText | Qt.ImhNoAutoUppercase
                height: Units.gu(4)
                font.pixelSize: Units.gu(36/13.5)
                anchors.left: parent.left
                anchors.right: timeFormatSwitch.left
                anchors.rightMargin: Units.gu(2)
                anchors.verticalCenter: parent.verticalCenter
                topPadding: 0; bottomPadding: 0
            }

            Switch {
                id: timeFormatSwitch
                objectName: "timeFormatSwitch"
                // Mirrored, so its label comes first and anchors.left puts it
                // on the right.
                LayoutMirroring.enabled: true
                text: "Time Format"

                LuneOSSwitch.textColor: "white"

                checked: currentTimeFormat === "HH12" ? false : true
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter

                LuneOSSwitch.labelOn: "24H"
                LuneOSSwitch.labelOff: "12H"

                onClicked:
                {
                    timeFormat = timeFormatSwitch.checked ? "HH24" : "HH12"
                    applySelectedTimeFormat(timeFormat)
                }
            }
        }

        ListView {
            id: timezoneList
            anchors.left: parent.left
            anchors.right: parent.right
            height: column.height - column.spacing - filterRow.height
            snapMode: ListView.SnapToItem	

            clip: true

            model: filteredTimezoneModel

            delegate: MouseArea {
                id: delegate
                height: Math.max(tzCountry.height+tzCity.height,
                                 tzDescription.height+tzOffset.height,
                                 tzCountry.height+tzDescription.height) + Units.gu(4.0)
                width: timezoneList.width

                Text {
                    id: tzCountry
                    width: parent.width / 2
                    anchors.top: parent.top
                    anchors.topMargin: Units.gu(1.5)
                    anchors.left: parent.left
                    color: delegate.ListView.isCurrentItem ? "white" : "#6e83a3"
                    font.pixelSize: FontUtils.sizeToPixels("20pt")
                    text: timezoneCountry ? timezoneCountry : ""
                    font.bold: true
                    wrapMode: Text.WordWrap
                }
                Text {
                    id: tzCity
                    width: parent.width / 2
                    anchors.top: tzCountry.bottom
                    color: delegate.ListView.isCurrentItem ? "white" : "#6e83a3"
                    font.pixelSize: FontUtils.sizeToPixels("13pt")
                    text: timezoneCity ? timezoneCity : ""
                    font.bold: true
                    wrapMode: Text.WordWrap
                }
                Text {
                    id: tzOffset
                    width: content.width
                    anchors.top: timezoneOffsetDST !=="" ? parent.top : undefined
                    anchors.topMargin: timezoneOffsetDST !=="" ? Units.gu(1.5) : undefined
                    anchors.verticalCenter: timezoneOffsetDST ==="" ? tzTime.verticalCenter : undefined
                    anchors.rightMargin: timezoneOffsetDST ==="" ? Units.gu(0.3) : undefined
                    anchors.right: timezoneOffsetDST ==="" ? tzTime.left : undefined
                    anchors.horizontalCenter: timezoneOffsetDST !=="" ? tzOffsetDST.horizontalCenter : undefined
                    color: delegate.ListView.isCurrentItem ? "white" : "#6e83a3"
                    font.pixelSize: FontUtils.sizeToPixels("11pt")
                    text: timezoneOffsetHours==="0:00" ? "UTC " : "UTC " + timezoneOffsetSign + timezoneOffsetHours
                    font.bold: true
                    horizontalAlignment: Text.AlignRight
                    wrapMode: Text.NoWrap
                    visible: true
                }
                Text {
                    id: tzOffsetDST
                    width: content.width
                    anchors.top: tzOffset.bottom
                    anchors.rightMargin: Units.gu(0.2)
                    anchors.right: tzTime.left
                    color: delegate.ListView.isCurrentItem ? "white" : "#6e83a3"
                    font.pixelSize: FontUtils.sizeToPixels("9pt")
                    text: timezoneOffsetDST
                    font.bold: true
                    horizontalAlignment: Text.AlignRight
                    wrapMode: Text.NoWrap
                    visible: timezoneOffsetDST !==""
                }
                Text {
                    id: tzTime
                    anchors.top: tzCountry.top
                    anchors.right: parent.right
                    color: delegate.ListView.isCurrentItem ? "white" : "#6e83a3"
                    font.pixelSize: FontUtils.sizeToPixels("20pt")
                    text: ""
                    font.bold: true
                    horizontalAlignment: Text.AlignRight
                    wrapMode: Text.WordWrap

                    Component.onCompleted: root.tzUpdated();

                    Connections {
                        target: root
                        function onTzUpdated() {
                            var adjustedTime =  new Date();
                            adjustedTime.setUTCMinutes(adjustedTime.getUTCMinutes() + timezoneDSTCorrection + timezoneOffsetFromUTC + adjustedTime.getTimezoneOffset());
                            tzTime.text = " | " + Qt.formatTime(adjustedTime, timeFormat === "HH24"? "hh:mm": "h:mm AP");
                        }
                    }
                }
                Text {
                    id: tzDescription
                    width: parent.width / 2
                    anchors.top: tzCity.top
                    anchors.right: parent.right
                    color: delegate.ListView.isCurrentItem ? "white" : "#6e83a3"
                    font.pixelSize: FontUtils.sizeToPixels("13pt")
                    text: timezoneDescription ? timezoneDescription : ""
                    font.bold: true
                    horizontalAlignment: Text.AlignRight
                    wrapMode: Text.WordWrap
                }
                Rectangle {
                    id: dividerRectangleTop
                    color: "#1e3355"
                    width: parent.width
                    height: Units.gu(1 / 10)
                    anchors.top: parent.top
                }
                Rectangle {
                    id: dividerRectangleBottom
                    color: "#1e3355"
                    width: parent.width
                    height: Units.gu(1 / 10)
                    anchors.top: parent.bottom
                }

                onClicked: {
                    timezoneList.currentIndex = index
                    applySelectedTimezone(timezoneCity, timezoneDescription, timezoneCountryCode, timezoneCountry, timezoneSupportsDST, timezoneZoneID, timezoneOffsetFromUTC, timezonePreferred)
                }
            }
        }
    }

    Timer {
        interval: 1000
        onTriggered: root.tzUpdated();
        repeat: true
        running: parent.StackView.status === StackView.Active
    }
}
