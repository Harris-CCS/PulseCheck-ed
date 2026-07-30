var validate = {

  isEmailAddress: function(value) {
    return /^[a-zA-Z0-9\'._-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$/.test(value);
  },

  isNotBlank: function(value) {
    return /\S/.test(value);
  },

  isPositiveInteger: function(value) {
    return /^\d+$/.test(value) && value > 0;
  },

  isNumberRange: function(value, sigFig) {
    var regex = sigFig ? new RegExp("^\\d+(\\.\\d{1," + sigFig + "})?\\s*-\\s*\\d+(\\.\\d{1," + sigFig + "})?$") : /^\d+(\.\d+)?\s*-\s*\d+(\.\d+)?$/;
    return regex.test(value);
  },

  isPositiveNumber: function(value, sigFig) {
    var regex = sigFig ? new RegExp("(^\\d+|^[0]*)(\\.\\d{1," + sigFig + "})?$") : /^\d+(\.\d+)?$/;
    return value > 0 && regex.test(value);
  }

};
