// ** I18N
Calendar._DN = new Array
("Duminica",
 "Luni",
 "Marti",
 "Miercuri",
 "Joi",
 "Vineri",
 "Sâmbata",
 "Duminica");
Calendar._SDN_len = 2;
Calendar._MN = new Array
("Ianuarie",
 "Februarie",
 "Martie",
 "Aprilie",
 "Mai",
 "Iunie",
 "Iulie",
 "August",
 "Septembrie",
 "Octombrie",
 "Noiembrie",
 "Decembrie");

Calendar._SMN = new Array
("Ian",
 "Feb",
 "Mar",
 "Apr",
 "Maj",
 "Iun",
 "Iul",
 "Aug",
 "Sep",
 "Oct",
 "Noi",
 "Dec");

Calendar._FD = 1;

// tooltips
Calendar._TT = {};

Calendar._TT["INFO"] = "Despre calendar";

Calendar._TT["ABOUT"] =
"DHTML Date/Time Selector\n" +
"(c) dynarch.com 2002-2005 / Author: Mihai Bazon\n" + // don't translate this this ;-)
"Pentru ultima versiune vizitati: http://www.dynarch.com/projects/calendar/\n" +
"Distribuit sub GNU LGPL.  See http://gnu.org/licenses/lgpl.html for details." +
"\n\n" +
"Selectia datei:\n" +
"- Folositi butoanele \xab, \xbb pentru a selecta anul\n" +
"- Folositi butoanele " + String.fromCharCode(0x2039) + ", " + String.fromCharCode(0x203a) + " pentru a selecta luna\n" +
"- Tineti butonul mouse-ului apasat pentru selectie mai rapida.";
Calendar._TT["ABOUT_TIME"] = "\n\n" +
"Selectia orei:\n" +
"- Click pe ora sau minut pentru a mari valoarea cu 1\n" +
"- Sau Shift-Click pentru a micsora valoarea cu 1\n" +
"- Sau Click si drag pentru a selecta mai repede.";

Calendar._TT["PREV_YEAR"] = "Anul precedent (lung pt menu)";
Calendar._TT["PREV_MONTH"] = "Luna precedenta (lung pt menu)";
Calendar._TT["GO_TODAY"] = "Data de azi";
Calendar._TT["NEXT_MONTH"] = "Luna urmatoare (lung pt menu)";
Calendar._TT["NEXT_YEAR"] = "Anul urmator (lung pt menu)";
Calendar._TT["SEL_DATE"] = "Selecteaza data";
Calendar._TT["DRAG_TO_MOVE"] = "Trage pentru a misca";
Calendar._TT["PART_TODAY"] = " (astazi)";
Calendar._TT["DAY_FIRST"] = "Afiseaza %s prima zi";
Calendar._TT["WEEKEND"] = "6,0";
Calendar._TT["CLOSE"] = "Închide";
Calendar._TT["TODAY"] = "Astazi";
Calendar._TT["TIME_PART"] = "(Shift-)Click sau drag pentru a selecta";

// date formats
Calendar._TT["DEF_DATE_FORMAT"] = "%d-%m-%Y";
Calendar._TT["TT_DATE_FORMAT"] = "%A, %d %B";

Calendar._TT["WK"] = "spt";
Calendar._TT["TIME"] = "Ora:";

Calendar._TT["MINS_EARLIER"] = "Minutes mai devreme:";
Calendar._TT["SET_TIME_PART"] = "A ezat a aranja timp la spre this multi minutes mai devreme:";