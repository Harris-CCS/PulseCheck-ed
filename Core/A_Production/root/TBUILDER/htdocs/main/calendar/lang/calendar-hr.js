/* Croatian language file for the DHTML Calendar version 0.9.2
* Author Krunoslav Zubrinic <krunoslav.zubrinic@vip.hr>, June 2003.
* Feel free to use this script under the terms of the GNU Lesser General
* Public License, as long as you do not remove or alter this notice.
*/

Calendar._DN = new Array
("Nedjelja",
 "Ponedjeljak",
 "Utorak",
 "Srijeda",
 "Cetvrtak",
 "Petak",
 "Subota",
 "Nedjelja");

Calendar._MN = new Array
("Sijecanj",
 "Veljaca",
 "Ožujak",
 "Travanj",
 "Svibanj",
 "Lipanj",
 "Srpanj",
 "Kolovoz",
 "Rujan",
 "Listopad",
 "Studeni",
 "Prosinac");

Calendar._SDN = new Array
("Ned",
 "Pon",
 "Uto",
 "Sri",
 "Cet",
 "Pet",
 "Sub",
 "Ned");

Calendar._SMN = new Array
("Sij",
 "Vel",
 "Ožu",
 "Pri",
 "Svi",
 "Lip",
 "Srp",
 "Kol",
 "Ruj",
 "Lis",
 "Stu",
 "Pro");

Calendar._FD = 1;

// tooltips
Calendar._TT = {};
Calendar._TT["INFO"] = "O kalendar";
Calendar._TT["ABOUT"] =
"DHTML Datum/Vrijeme Birac\n" +
"(c) dynarch.com 2002-2005 / Autor: Mihai Bazon\n" + // don't translate this this ;-)
"Za najnoviji inacici gostovanje: http://www.dynarch.com/projects/calendar/\n" +
"Rasporeden pod GNU LGPL.  Vidjeti http://gnu.org/licenses/lgpl.html za detalje." +
"\n\n" +
"Datum izbor:\n" +
"- Iskoristiti \xab, \xbb gumb to odabran godina\n" +
"- Iskoristiti " + String.fromCharCode(0x2039) + ", " + String.fromCharCode(0x203a) + " gumb to odabran mjesec\n" +
"- Održavati se miš gumb na bilo koji od gore navedeni gumb za brže izbor.";
Calendar._TT["ABOUT_TIME"] = "\n\n" +
"Vrijeme izbor:\n" +
"- Kliknite na bilo koji dana vrijeme dio to povecanje Internet\n" +
"- ili Promjena - klik to smanjenje Internet\n" +
"- ili klik i vuci za brže izbor.";
Calendar._TT["TOGGLE"] = "Promjeni dan s kojim pocinje tjedan";
Calendar._TT["PREV_YEAR"] = "Prethodna godina (dugi pritisak za meni)";
Calendar._TT["PREV_MONTH"] = "Prethodni mjesec (dugi pritisak za meni)";
Calendar._TT["GO_TODAY"] = "Idi na tekuci dan";
Calendar._TT["NEXT_MONTH"] = "Slijedeci mjesec (dugi pritisak za meni)";
Calendar._TT["NEXT_YEAR"] = "Slijedeca godina (dugi pritisak za meni)";
Calendar._TT["SEL_DATE"] = "Izaberite datum";
Calendar._TT["DRAG_TO_MOVE"] = "Pritisni i povuci za promjenu pozicije";
Calendar._TT["PART_TODAY"] = " (danas)";
Calendar._TT["MON_FIRST"] = "Prikaži ponedjeljak kao prvi dan";
Calendar._TT["SUN_FIRST"] = "Prikaži nedjelju kao prvi dan";
Calendar._TT["CLOSE"] = "Zatvori";
Calendar._TT["TODAY"] = "Danas";
Calendar._TT["DAY_FIRST"] = "Otkriti %s najprije";
Calendar._TT["TIME_PART"] = "(Promjena-) klik ili vuci to Chanel vrijednost";

Calendar._TT["WEEKEND"] = "0,6";

// date formats
Calendar._TT["DEF_DATE_FORMAT"] = "dd-mm-y";
Calendar._TT["TT_DATE_FORMAT"] = "DD, dd.mm.y";

Calendar._TT["WK"] = "Tje";
Calendar._TT["TIME"] = "Vrijeme:";

Calendar._TT["MINS_EARLIER"] = "Minuta ranije:";
Calendar._TT["SET_TIME_PART"] = "Zalazak vrijeme to ovaj mnogobrojan minuta ranije:";