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

.pragma library

// The systemservice timeFormat ("HH12" or "HH24") a locale uses by default.
// Some locales write a 24-hour clock with an AM/PM marker as well, so it is
// HH12 only for a 12-hour hour (a small "h" first) with an AM/PM marker.
function forLocale(languageCode, countryCode) {
    var format = Qt.locale(languageCode + "_" + String(countryCode).toUpperCase()).timeFormat();
    return (format.toUpperCase().indexOf("A") !== -1 && format.substring(0, 1) === "h") ? "HH12" : "HH24";
}
