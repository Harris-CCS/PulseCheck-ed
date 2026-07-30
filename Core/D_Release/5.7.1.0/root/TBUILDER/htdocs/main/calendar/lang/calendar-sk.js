// ** I18N

// Calendar SK language
// Author: Peter Valach (pvalach@gmx.net)
// Encoding: utf-8
// Last update: 2003/10/29
// Distributed under the same terms as the calendar itself.

// full day names
Calendar._DN = new Array
("NedeÄla",
 "Pondelok",
 "Utorok",
 "Streda",
 "L tvrtok",
 "Piatok",
 "Sobota",
 "NedeÄla");

// short day names
Calendar._SDN = new Array
("Ned",
 "Pon",
 "Uto",
 "Str",
 "L tv",
 "Pia",
 "Sob",
 "Ned");

// full month names
Calendar._MN = new Array
("JanuA?r",
 "FebruA?r",
 "Marec",
 "AprA­l",
 "MA?j",
 "JAsn",
 "JAsl",
 "August",
 "September",
 "OktAlber",
 "November",
 "December");

// short month names
Calendar._SMN = new Array
("Jan",
 "Feb",
 "Mar",
 "Apr",
 "MA?j",
 "JAsn",
 "JAsl",
 "Aug",
 "Sep",
 "Okt",
 "Nov",
 "Dec");

Calendar._FD = 1;

// tooltips
Calendar._TT = {};
Calendar._TT["INFO"] = "O kalendA?ri";

Calendar._TT["ABOUT"] =
"DHTML Date/Time Selector\n" +
"(c) dynarch.com 2002-2005 / Author: Mihai Bazon\n" +
"PoslednAs verziu nA?jdete na: http://www.dynarch.com/projects/calendar/\n" +
"DistribuovanA© pod GNU LGPL.  ViÄZ http://gnu.org/licenses/lgpl.html pre detaily." +
"\n\n" +
"VA?ber dA?tumu:\n" +
"- PouLlite tlaÄTidlA? \xab, \xbb pre vA?ber roku\n" +
"- PouLlite tlaÄTidlA? " + String.fromCharCode(0x2039) + ", " + String.fromCharCode(0x203a) + " pre vA?ber mesiaca\n" +
"- Ak ktorA©koÄlvek z tA?chto tlaÄTidiel podrLlA­te dlhL?ie, zobrazA­ sa rA?chly vA?ber.";
Calendar._TT["ABOUT_TIME"] = "\n\n" +
"VA?ber ÄTasu:\n" +
"- Kliknutie na niektorAs poloLlku ÄTasu ju zvA?L?i\n" +
"- Shift-klik ju znA­Lli\n" +
"- Ak podrLlA­te tlaÄTA­tko stlaÄTenA©, posAsvanA­m menA­te hodnotu.";

Calendar._TT["PREV_YEAR"] = "PredoL?lA? rok (podrLlte pre menu)";
Calendar._TT["PREV_MONTH"] = "PredoL?lA? mesiac (podrLlte pre menu)";
Calendar._TT["GO_TODAY"] = "PrejsLA na dneL?ok";
Calendar._TT["NEXT_MONTH"] = "Nasl. mesiac (podrLlte pre menu)";
Calendar._TT["NEXT_YEAR"] = "Nasl. rok (podrLlte pre menu)";
Calendar._TT["SEL_DATE"] = "ZvoÄlte dA?tum";
Calendar._TT["DRAG_TO_MOVE"] = "PodrLlanA­m tlaÄTA­tka zmenA­te polohu";
Calendar._TT["PART_TODAY"] = " (dnes)";
Calendar._TT["MON_FIRST"] = "ZobraziLA pondelok ako prvA?";
Calendar._TT["SUN_FIRST"] = "ZobraziLA nedeÄlu ako prvAs";
Calendar._TT["CLOSE"] = "ZavrieLA";
Calendar._TT["TODAY"] = "Dnes";
Calendar._TT["TIME_PART"] = "(Shift-)klik/LAahanie zmenA­ hodnotu";
Calendar._TT["DAY_FIRST"] = "Vystavit %s prvý";
Calendar._TT["WEEKEND"] = "6,0";

// date formats
Calendar._TT["DEF_DATE_FORMAT"] = "$d. %m. %Y";
Calendar._TT["TT_DATE_FORMAT"] = "%a, %e. %b";

Calendar._TT["WK"] = "tA?Ll";
Calendar._TT["TIME"] = "Cas:";

Calendar._TT["MINS_EARLIER"] = "Minuty hrabe:";
Calendar._TT["SET_TIME_PART"] = "Dát cas až k tato mnoho minuty hrabe:";