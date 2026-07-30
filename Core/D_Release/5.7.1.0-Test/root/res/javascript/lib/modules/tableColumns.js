define(["jquery"],
function($){


	var TableColumns = {

		// Split the data into multiple columns that remain vertically sorted
		// Assumes the data is already sorted
		dataToMultipleColumns: function(data, columnCount) {
			var convertedData = [];

			var rows = Math.ceil(data.length / columnCount);

			for (var i=0; i<rows; i++) {
				var tempData = [];

				for (var j=0; j<columnCount; j++) {
					if (_.isUndefined(data[i + (j * rows)])) {
            tempData.push({});
					}
          else {
						tempData.push(data[i + (j * rows)]);
          }
				}

				convertedData.push(tempData);

			}

			return convertedData;
		}
	}

	return TableColumns;

});
