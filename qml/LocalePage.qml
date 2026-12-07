/*
 * Copyright (C) 2014 Simon Busch <morphis@gravedo.de>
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
 * You should have received a copy of the GNU General Public License
 * along with this program.  If not, see <http://www.gnu.org/licenses/>
 */

import QtQuick 2.6
import QtQuick.Controls 2.0

import LuneOS.Service 1.0
import LunaNext.Common 0.1
import firstuse 1.0

import "js/TimeFormat.js" as TimeFormat

BasePage {
    id: localePage

    title: "Select your Language"
    forwardButtonText: "Next"
    keyboardFocusItem: filterTextField

    property variant currentLocale: null
    property int currentLocaleIndex: 0

    NetworkIdCountryMapper {
        id: networkIdCountryMapper
    }
	
    LunaService {
        id: service
        objectName: "localeService"
        name: "org.webosports.app.firstuse"
        usePrivateBus: true
    }

    // Centres the row at index, then moves the list up to the nearest whole
    // row: centring alone can leave the top row half hidden under the filter
    // field. All rows are the same height.
    function showRow(index) {
        localeList.positionViewAtIndex(index, ListView.Center)
        var rowHeight = Units.gu(4)
        var above = localeList.contentY - localeList.originY
        localeList.contentY = localeList.originY + Math.floor(above / rowHeight) * rowHeight
    }

    function applySelectedLocale(languageCode, countryCode, countryName) {
        var request = {
            locale: {
                "languageCode": languageCode,
                "countryCode": countryCode,
                "phoneRegion": {
                    "countryCode": countryCode,
                    "countryName": countryName
                }
            }
        };
        //A different locale brings its own clock: 24 hours for most of the world,
        //12 for the United States and the like. Only when the locale really
        //changes, so that a format chosen for the current one is kept.
        if (currentLocale === null || currentLocale.languageCode !== languageCode ||
                currentLocale.countryCode !== countryCode) {
            request.timeFormat = TimeFormat.forLocale(languageCode, countryCode);
        }

        service.call("luna://com.palm.systemservice/setPreferences", JSON.stringify(request), function () {setPreferencesSuccess(request);}, setPreferencesFailure);

        function setPreferencesSuccess (request) {
            console.log("setPreferencesSuccess")
            currentLocale = request.locale;
                }

        function setPreferencesFailure (message) {
            console.log("setPreferencesFailure")
                }
    }

    Component.onCompleted: {
        networkIdCountryMapper.loadData()
        service.call("luna://com.palm.systemservice/getPreferences", JSON.stringify({keys: ["locale"]}), getPrefsSuccess, getPrefsFailure);

        function getPrefsSuccess(message) {
            console.log("getPreferencesSuccess");
                    var response = JSON.parse(message.payload);

                    if (response.locale !== undefined) {
                        currentLocale = response.locale;
                        console.log("Current locale " + JSON.stringify(currentLocale));
                    }

                    // now we can fetch all possible values and setup our model
                    service.call("luna://com.palm.systemservice/getPreferenceValues", JSON.stringify({key: "locale"}), fetchLocalesSuccess, fetchLocalesFailure);

                    function fetchLocalesSuccess (message) {
                        console.log("fetchLocaleSuccess");
                                var response = JSON.parse(message.payload);
                                localeModel.clear();

                                if (response.locale && response.locale.length > 0) {
                                    var currentIndex = 0;
                                    for (var n = 0; n < response.locale.length; n++) {
                                        var locale = response.locale[n];

                                        for (var m = 0; m < locale.countries.length; m++) {
                                            var country = locale.countries[m];

                                            if (locale.languageCode === currentLocale.languageCode &&
                                                country.countryCode === currentLocale.countryCode)
                                            {
                                                console.log("Current locale is " + locale.languageName + " (" + country.countryName + ")");
                                                currentLocaleIndex = currentIndex;
                                            }

                                            localeModel.append({
                                                languageName: locale.languageName,
                                                languageCode: locale.languageCode,
                                                countryName: country.countryName,
                                                countryCode: country.countryCode
                                            });

                                            currentIndex++;
                                        }
                                    }
                                }

                                localeList.currentIndex = currentLocaleIndex;
                                showRow(currentLocaleIndex);
                                filteredLocaleModel.syncWithFilter();
                            }

                    function fetchLocalesFailure (message) {
                        console.log("Unable to fetch locales")
                            }

                }

        function getPrefsFailure(message)
        {
            console.log("Unable to fetch preferences")
        }
    }

    ListModel {
        id: localeModel
    }

    ListModel {
        id: filteredLocaleModel
        property string filter: filterTextField.text
        onFilterChanged: syncWithFilter();

            function syncWithFilter() {
                filteredLocaleModel.clear()
                var index = -1;
                for( var i = 0; i < localeModel.count; ++i ) {
                    var localeItem = localeModel.get(i);
                    var filterLowered = filter.toLowerCase();
                    if( filterLowered.length === 0 ||
                        localeItem.languageName.toLowerCase().indexOf(filterLowered) >= 0 )
                    {
                        filteredLocaleModel.append(localeItem);
                        if ( (currentLocale.languageCode === localeItem.languageCode)
                           &&(currentLocale.countryCode === localeItem.countryCode) )
                        {
                            index = filteredLocaleModel.count - 1;
                        }
                    }
                }
                localeList.currentIndex = index
                showRow(index)
            }
        }

    Column {
        id: column
        anchors.fill: content
        spacing: Units.gu(1)

        TextField {
            id: filterTextField
            objectName: "filterTextField"
            placeholderText: "Filter list..."
            // A filter, not prose: no words offered for it. On a hardware keyboard
            // the candidate bar was the whole panel, and it covered Back and Next.
            inputMethodHints: Qt.ImhNoPredictiveText | Qt.ImhNoAutoUppercase
            height: Units.gu(4)
            font.pixelSize: Units.gu(36/13.5)
            bottomPadding: 0
            topPadding: 0
            width: parent.width * 0.95
        }
		
        ListView {
            id: localeList
            anchors.left: parent.left
            anchors.right: parent.right
            height: column.height - column.spacing - filterTextField.height
			clip: true

            model: filteredLocaleModel

            delegate: MouseArea {
                id: delegate
                height: Units.gu(4)
                width: localeList.width
                Text {
                    id: name
                    anchors.fill: parent
                    color: "white"
                    font.pixelSize: FontUtils.sizeToPixels("large")
                    text: languageName + " (" + countryName + ")"
                    font.bold: delegate.ListView.isCurrentItem
                }
                onClicked: {
                    localeList.currentIndex = index;
                    applySelectedLocale(languageCode, countryCode, countryName);
                }
            }
        }
    }
}
