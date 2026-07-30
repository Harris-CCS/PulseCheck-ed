// ** I18N
// Calendar PL language
// Author: Artur Filipiak, <imagen@poczta.fm>
// January, 2004
// Encoding: UTF-8
Calendar._DN = new Array
("Niedziela", "Poniedzialek", "Wtorek", "Sroda", "Czwartek", "Piatek", "Sobota", "Niedziela");

Calendar._SDN = new Array
("N", "Pn", "Wt", "Sr", "Cz", "Pt", "So", "N");

Calendar._MN = new Array
("Styczen", "Luty", "Marzec", "Kwiecien", "Maj", "Czerwiec", "Lipiec", "Sierpien", "Wrzesien", "Pazdziernik", "Listopad", "Grudzien");

Calendar._SMN = new Array
("Sty", "Lut", "Mar", "Kwi", "Maj", "Cze", "Lip", "Sie", "Wrz", "Paz", "Lis", "Gru");

Calendar._FD = 1;

// tooltips
Calendar._TT = {};
Calendar._TT["INFO"] = "O kalendarzu";

Calendar._TT["ABOUT"] =
"DHTML Date/Time Selector\n" +
"(c) dynarch.com 2002-2005 / Author: Mihai Bazon\n" + // don't translate this this ;-)
"For latest version visit: http://www.dynarch.com/projects/calendar/\n" +
"Distributed under GNU LGPL.  See http://gnu.org/licenses/lgpl.html for details." +
"\n\n" +
"Wybór daty:\n" +
"- aby wybrac rok uzyj przycisków \xab, \xbb\n" +
"- aby wybrac miesiac uzyj przycisków " + String.fromCharCode(0x2039) + ", " + String.fromCharCode(0x203a) + "\n" +
"- aby przyspieszyc wybór przytrzymaj wcisniety przycisk myszy nad ww. przyciskami.";
Calendar._TT["ABOUT_TIME"] = "\n\n" +
"Wybór czasu:\n" +
"- aby zwiekszyc wartosc kliknij na dowolnym elemencie selekcji czasu\n" +
"- aby zmniejszyc wartosc uzyj dodatkowo klawisza Shift\n" +
"- mozesz równiez poruszac myszke w lewo i prawo wraz z wcisnietym lewym klawiszem.";

Calendar._TT["PREV_YEAR"] = "Poprz. rok (przytrzymaj dla menu)";
Calendar._TT["PREV_MONTH"] = "Poprz. miesiac (przytrzymaj dla menu)";
Calendar._TT["GO_TODAY"] = "Pokaz dzis";
Calendar._TT["NEXT_MONTH"] = "Nast. miesiac (przytrzymaj dla menu)";
Calendar._TT["NEXT_YEAR"] = "Nast. rok (przytrzymaj dla menu)";
Calendar._TT["SEL_DATE"] = "Wybierz date";
Calendar._TT["DRAG_TO_MOVE"] = "Przesun okienko";
Calendar._TT["PART_TODAY"] = " (dzis)";
Calendar._TT["MON_FIRST"] = "Pokaz Poniedzialek jako pierwszy";
Calendar._TT["SUN_FIRST"] = "Pokaz Niedziele jako pierwsza";
Calendar._TT["CLOSE"] = "Zamknij";
Calendar._TT["TODAY"] = "Dzis";
Calendar._TT["TIME_PART"] = "(Shift-)klik | drag, aby zmienic wartosc";
Calendar._TT["DAY_FIRST"] = "Okazywac %s pierwszy";
Calendar._TT["WEEKEND"] = "6,0";

// date formats
Calendar._TT["DEF_DATE_FORMAT"] = "%Y.%m.%d";
Calendar._TT["TT_DATE_FORMAT"] = "%a, %b %e";

Calendar._TT["WK"] = "wk";
Calendar._TT["TIME"] = "Czas:";

Calendar._TT["MINS_EARLIER"] = "Minuty wczesniej:";
Calendar._TT["SET_TIME_PART"] = "Umieszczac czas wobec ten duzo minuty wczesniej:";