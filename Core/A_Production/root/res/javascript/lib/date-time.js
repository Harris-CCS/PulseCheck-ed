define(["handlebars", "formatDate"],
function(Handlebars) {
  var DateTime = {};

  function getShortDateFormat() {
    if (!Date.shortDateFormat || Date.shortDateFormat == "%x") {
      Date.shortDateFormat = "%m/%d/%Y";
    }
    return Date.shortDateFormat;
  }
  function getLongDateFormat() {
    if (!Date.longDateFormat || Date.longDateFormat == "%c") {
      Date.longDateFormat = "%a %b %d, %Y";
    }
    return Date.longDateFormat;
  }

  DateTime.getIbexTimeParts = function(date) {
      var timeDetails = {};
      if (date.getMonth() + 1 < 10) {
          timeDetails.month = '0' + (date.getMonth() + 1); 
      } else {
          timeDetails.month = date.getMonth() + 1;
      }

      if (date.getDate() < 10) {
          timeDetails.day = '0' + (date.getDate()); 
      } else {
          timeDetails.day = date.getDate();
      }

      if (date.getHours() < 10) {
          timeDetails.hours = '0' + date.getHours();
      } else {
          timeDetails.hours = date.getHours();
      }

      if (date.getMinutes() < 10) {
          timeDetails.minutes = '0' + date.getMinutes(); 
      } else {
          timeDetails.minutes = date.getMinutes();
      }

      if (date.getSeconds() < 10) {
          timeDetails.seconds = '0' + date.getSeconds(); 
      } else {
          timeDetails.seconds = date.getSeconds();
      }

      timeDetails.year = date.getFullYear();

      timeDetails.timestamp = timeDetails.year
                              + '' + timeDetails.month
                              + '' + timeDetails.day
                              + '' + timeDetails.hours
                              + '' + timeDetails.minutes
                              + '' + timeDetails.seconds;
      return timeDetails;
  }


  DateTime.fromSQL = function(sqlDate) {
    var date;
    if (isNaN(Date.parse(sqlDate))) {
      var splitDate = sqlDate.split(" ");
      var YMD = splitDate[0].split("-");
      var HMS = splitDate[1].split(/[:\.]/);

      var offset = splitDate.length > 2 ? splitDate[2].split(":") : '';
      date = new Date();
      date.setUTCFullYear(parseInt(YMD[0], 10), parseInt(YMD[1], 10)-1, parseInt(YMD[2], 10));


      if (HMS.length > 3) {
        date.setUTCHours(parseInt(HMS[0], 10), parseInt(HMS[1], 10), parseInt(HMS[2], 10), parseInt(HMS[3].substr(0,3), 10));
      
      } else {
        date.setUTCHours(parseInt(HMS[0], 10), parseInt(HMS[1], 10), parseInt(HMS[2], 10));
      
      }

      if (offset.length) {
        var minutes = -60 * parseInt(offset[0], 10) + parseInt(offset[1], 10);
        if (minutes) {
          date.setMinutes(date.getMinutes() + minutes);
        }
      }
    }
    else {
      date = new Date(Date.parse(sqlDate));
    }
    return date;
  };

  DateTime.toFormatFromSQL = function(date, format) {
    date = DateTime.fromSQL(date);
    return date.format(format);
  }

  DateTime.toShortDate = function(date) {
    return date.format(getShortDateFormat());
  };

  DateTime.toLongDate = function(date) {
    return date.format(getLongDateFormat());
  };

  DateTime.toShortDateTime = function(date) {
    return date.format(getShortDateFormat()+" %H:%M");
  }

  DateTime.toLongDateTime = function(date) {
    if (typeof date == "object") {
      return date.format(getLongDateFormat()+" %H:%M");
    }
    else {
      return DateTime.toFormatFromSQL(date, getLongDateFormat()+" %H:%M");
    }
  }

  DateTime.toTime = function(date) {
    return date.format("%H:%M");
  }

  DateTime.toShortDateOrTime = function(date) {
    var shortDate = DateTime.toShortDate(date);
    if (shortDate == DateTime.toShortDate(new Date())) {
      return DateTime.toTime(date);
    }
    return shortDate;
  }

  DateTime.fromSQLToShortDateTime = function(sqlDate) {
    var date = DateTime.fromSQL(date);
    return DateTime.toShortDateTime(date);
  }


  Handlebars.registerHelper('DateTime-toShortDateOrTime', DateTime.toShortDateOrTime);
  Handlebars.registerHelper('DateTime-toShortDateTime', DateTime.toShortDateTime);
  Handlebars.registerHelper('DateTime-toLongDateTime', DateTime.toLongDateTime);
  Handlebars.registerHelper('DateTime-toFormatFromSQL', DateTime.toFormatFromSQL);

  return DateTime;
});
