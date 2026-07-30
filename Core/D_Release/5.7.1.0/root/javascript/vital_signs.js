define(["jquery", "underscore", "handlebars", "lib/templates", "lib/stylesheets", "lib/date-time", "lib/helpers/form-helpers"],
function($, _, Handlebars, Templates, CSS, DateTime){

    CSS.load("triage");

    Handlebars.registerHelper('renderAssessmentValues', function(assessments, assessmentValues, sectionIndex, columnIndex){
        var totalColumns = $("tr.template_footer").closest("table").find("tr.template_row:first td").length - 2;

        var currentColumns = assessments[sectionIndex].columns.length;
        var columns = 0;
        var html = '';

        _.each(assessmentValues, function(values, index){
        
            var offset = 1;
            for (var i = 0; i<sectionIndex; i++) {
                offset += assessments[i].columns.length;
            }

            if (values.length - 1 < offset + columnIndex) {
                return;
            }

            html += '<td class="template">' + values[offset + columnIndex] + '</td>';
            columns++;
        });

        if (columns < totalColumns) {
            while (columns < totalColumns) {
                columns++;
                html += '<td class="template">&nbsp;</td>';
            }
        }

        return new Handlebars.SafeString(html);
    });

    window.VitalSigns = {

        initialize: function() {
            this.data = null;
            this.template = Templates.getTemplate("vital-signs.form-template");
            this.data = vitalSignData;
            var self = this;
        },

        render: function(element, options){
            options = _.isUndefined(options) ? {} : options;
            var self = this;
            var calendarInfo = this.getCalendarInfo();
 
            if (!_.isUndefined(options.viewTemplate)) {
                this.template = Templates.getTemplate(options.viewTemplate);
            }

            _.each(this.data, function(vitalHeader, index, vitalHeaders) {
              
                var partName = vitalHeader.name.toLowerCase().replace(/\s/g, '-');
                var vitalHeaderTemplate = Templates.getTemplate("vital-signs.parts." + partName + "-template");

                if ( partName == 'o2-sat' ) {
                    vitalHeaders[index].selectId = 'O21';
                    if ( vitalHeader.attributes[0].options.length == 0 && vitalHeader.attributes[1].options.length == 0) {
                        vitalHeaders[index].textAttribute = true;
                        vitalHeaders[index].textValue = vsPrevious.ao21;
                    }
                }
                else if ( partName == 'end-tidal-co2' ) {
                    vitalHeaders[index].selectId = 'EndTidal';
                }
                else {
                    vitalHeaders[index].selectId = vitalHeader.name;
                }

                // assign selected id to the default setting
                for ( var i = 0; i <= 1; i++ ) {
                    var optionList = vitalHeader.attributes[i].options;
                    if ( optionList.length > 0 ) {
                        for ( var j = 0; j < optionList.length; j++ ) {
                            if ( optionList[j].status == 'D' ) {
                                vitalHeaders[index].attributes[i].selectedAttr = optionList[j].name;
                            }
                        }
                    }
                }

                var vsVal;
                var vsVal_1;
                var attrVal;
                var attrVal_1;
                if ( vsPrevious != undefined ) {
                    switch ( partName ) {
                    case 'bp':
                        vsVal     = vsPrevious.bps;
                        vsVal_1   = vsPrevious.bpd;
                        attrVal   = vsPrevious.abp;
                        attrVal_1 = vsPrevious.abp_1;
                        break;
                    case 'map':
                        vsVal     = vsPrevious.map;
                        attrVal   = vsPrevious.amap;
                        attrVal_1 = vsPrevious.amap_1;
                        break;
                    case 'pulse':
                        vsVal     = vsPrevious.pulse;
                        attrVal   = vsPrevious.apulse;
                        attrVal_1 = vsPrevious.apulse_1;
                        break;
                    case 'resp':
                        vsVal     = vsPrevious.resp;
                        attrVal   = vsPrevious.aresp;
                        attrVal_1 = vsPrevious.aresp_1;
                        break;
                    case 'temp':
                        vsVal     = vsPrevious.temp;
                        attrVal   = vsPrevious.atemp;
                        attrVal_1 = vsPrevious.atemp_1;
                        break;
                    case 'pain':
                        vsVal     = vsPrevious.pain;
                        attrVal   = vsPrevious.apain;
                        attrVal_1 = vsPrevious.apain_1;
                        break;
                    case 'o2-sat':
                        vsVal     = vsPrevious.o21;
                        attrVal   = vsPrevious.ao21;
                        attrVal_1 = vsPrevious.ao21_1;
                        break;
                    case 'end-tidal-co2':
                        vsVal     = vsPrevious.endtidal;
                        attrVal   = vsPrevious.aendtidal;
                        attrVal_1 = vsPrevious.aendtidal_1;
                        break;
                    }
                    if ( attrVal && vitalHeaders[index].attributes[0] )
                      vitalHeaders[index].attributes[0].selectedAttr = attrVal;
                    if ( attrVal_1 &&  vitalHeaders[index].attributes[1] )
                      vitalHeaders[index].attributes[1].selectedAttr = attrVal_1;
                }

                // allow previous/monitor value(s) to be passed thru if not in the selection list
                var previousAttrs = [ attrVal, attrVal_1 ];
                for ( var i = 0; i <= 1; i++ ) {
                    var optionList = vitalHeader.attributes[i].options;
                    if ( previousAttrs[i] && optionList.length > 0 ) {
                        var optionExists = false;
                        for (var j=0; j < optionList.length; j++) {
                            if ( previousAttrs[i] == optionList[j].name || previousAttrs[i] == optionList[j].name ) {
                                optionExists = true;
                            }
                        }
                        if ( ! optionExists ) {
                            vitalHeaders[index].attributes[0].options.push( {
                              "status": "A",
                              "name": previousAttrs[i],
                              "code": previousAttrs[i]
                            } );
                        }
                    }
                }

                var data = {
                    vs_val: vsVal,
                    vs_val_1: vsVal_1,
                    template: !_.isUndefined(options.template) && options.template == true,
                    numericOnly: window.vitalsNumericOnly,
                    requireAttributes: vitalHeader.dataItem == 'R',
                    onKeyUp: ( window.vitalsNumericOnly || vitalHeader.dataItem == 'R' )
                };

                vitalHeaders[index].vsRequired  = ( vitalHeader.vsDataItem == 'R' );
                vitalHeaders[index].extraRender = vitalHeaderTemplate(data);
                
                // flowsheet history info
                if ( vsFlowsheet.assessments ) {
                  vitalHeaders[index].show     = vsFlowsheet.showDeletes;
                  vitalHeaders[index].inactive = vsFlowsheet.assessments[0].inactive;
                  vitalHeaders[index].id       = vsFlowsheet.assessments[0].row[index].id;
                  vitalHeaders[index].header   = vsFlowsheet.assessments[0].row[index].header;
                  vitalHeaders[index].data     = vsFlowsheet.assessments[0].row[index].data;
                }
            });

            // create the 'Time' row
            if ( vsFlowsheet.assessments ) {
                this.data.unshift ({
                    "isTime": true,
                    "vsDataItem":"P",
                    "dataItem":"P",
                    "header":"Time",
                    "id":"TIME",
                    "show":"none",
                    "inactive":"false",
                    "data":vsFlowsheet.assessments[0].row[this.data.length].data
                });
            }
            
            
            var templateData = _.isUndefined(options.data) ? {} : options.data;
            templateData.vitalHeaders = this.data;
            if ( vsFlowsheet.assessments ) templateData.timeInfo = vsFlowsheet.assessments[0].row[this.data.length-1].data;
            templateData.time = this.getCalendarInfo();
            
            templateData.template = !_.isUndefined(options.template) && options.template == true;

            var html = this.template(templateData);

            if (typeof element == "string") {
                $(element).html(html);
            }
            else {
                element.after(html);
            }

            if (! options.template) {
              this.setupTimeCalendar(vsPrevious.time);
            }
        },

        // On the flowsheet page, append assessments when the link is clicked from the left side
        renderAssessment: function(event) {
            event.preventDefault();
            
            var $link = $(event.target);

            $.ajax({
                url: 'ibex83.ibx',
                type: 'GET',
                data: {action: 'getAssessment', a: $link.data("id")},
                success: function(response) {
                    $link.remove();

                    if (response.length == 0) {
                        alert("This assessment has no inputs");
                        return;
                    }
                    var padding = $("tr.template_footer").closest("table").find("tr.template_row:last td").length - 2;

                    var data = {
                        title: $link.text(),
                        row: response,
                        padding: new Array(padding + 1).join(1).split(''),
                        colspan: padding + 2
                    };

                    var template = Templates.getTemplate("flowsheet.assessment-template");
                    $("tr.template_footer").before(template(data));

                },
                error: function(response) {
                    alert("Could not load assessment");
                }
            });
        },

        renderExistingAssessments: function() {
            var template = Templates.getTemplate("flowsheet.assessment-template");
            var padding = $("tr.template_footer").closest("table").find("tr.template_row:first td").length - 2;

            var showInactives = false;
            if (window.location.href.indexOf('?') !== -1) {
                var querystring = window.location.href.slice(window.location.href.indexOf('?') + 1);

                var pieces = querystring.split('&');

                _.each(pieces, function(piece){
                    var query = piece.split('=');

                    if (query[0] == 'm' && query[1] == 'i') {
                        showInactives = true;
                        return;
                    }
                });

            }

            var self = this;
            _.each(vsFlowsheet.assessments, function(assessment, index){
                if (assessment.title == "VITAL SIGNS") return;
                
                _.each(assessment.row, function(row){
                    if ( vsPrevious.assessments && vsPrevious.assessments[row.header] ) {
                        row.prev = vsPrevious.assessments[row.header];
                    }
                });
                if ( vsPrevious.assessments && vsPrevious.assessments[assessment.title] ) {
                }
                
                $("tr.template_footer").before(template({
                  colspan: ( vsFlowsheet.colspan ),
                  title:  assessment.title,
                  status: assessment.status,
                  row:    assessment.row
                }));
            });
        },

        setupTimeCalendar: function(prevTime){
            var date = prevTime ?  new Date( prevTime * 1000 ) : new Date();
            var timeDetails = DateTime.getIbexTimeParts(date);
            Calendar.setup({
                inputField : "VVETime_val",
                ifFormat : "%Y%m%d%H%M%S",
                button : "VVETime_calpic",
                weekNumbers : true,
                range : new Array(timeDetails.year - 130, timeDetails.year),
                showsTime : true,
                showBackTimes : true,
                timeFormat : 24,
                singleClick : false,
                onClose : onNewCalExit,
                showClear : true
            });

            var inputFields = ["yy", "dd", "mm", "hh", "min"];
            _.each(inputFields, function(inputField){
                var $field = $("#VVETime" + inputField);

                $field.focus(function(event){
                    hlight(this);
                });
//                .blur(function(event){
//                    restore(this);
//                });

            })

            if ( prevTime ) {
              jQuery('#VVETime_val').val(prevTime);
              jQuery('#VVETimeyy').val(prevTime.substr(0,4));
              jQuery('#VVETimemm').val(prevTime.substr(4,2));
              jQuery('#VVETimedd').val(prevTime.substr(6,2));
              jQuery('#VVETimehh').val(prevTime.substr(8,2));
              jQuery('#VVETimemin').val(prevTime.substr(10,2));
            }

        },

        getCalendarInfo: function() {
            // date code needs to be revisited for daylight savings time
            var patibex = currentPatient.IBEX;

            if (patibex.length == 14) {
              patibex = patibex.substr(0,12) + '00';
            }

            var time = {
                namespace: 'VVETime',
                datetime: '',
                timestamp: servertimestamp,
                maxTime: maxservertimestamp,
                minTime: patibex,
                year: servertimestamp.substr(0,4),
                month: servertimestamp.substr(4,2),
                day: servertimestamp.substr(6,2),
                hours: servertimestamp.substr(8,2),
                minutes: servertimestamp.substr(10,2),
                seconds: servertimestamp.substr(12,2),
                minyear: patibex.substr(0,4),
                minmonth: patibex.substr(4,2),
                minday: patibex.substr(6,2),
                minhours: patibex.substr(8,2),
                minminutes: patibex.substr(10,2),
                maxyear: maxservertimestamp.substr(0,4),
                maxmonth: maxservertimestamp.substr(4,2),
                maxday: maxservertimestamp.substr(6,2),
                maxhours: maxservertimestamp.substr(8,2),
                maxminutes: maxservertimestamp.substr(10,2),
                dmyFormat: dateformat.dmy,
                ydmFormat: dateformat.ydm,
                ymdFormat: dateformat.ymd,
                mdyFormat: dateformat.mdy

            }

            return time;
        },

        validate_vitals: function(options) {
            options = _.isUndefined(options) ? {} : options;
            var errors = [];

            _.each(this.data, function(vitalHeader, index, vitalHeaders){
               
                if ( vitalHeader.header == 'Time' )  return;
                 var input_ok = true;
                if ( vitalHeader.name == 'BP' )  {
                    input_ok = ( jQuery('#VVEBPS').val().match(/\S/) != null || jQuery('#VVEBPD').val().match(/\S/) != null );
                }
                else {
                	  input_ok = jQuery('#VVE' + vitalHeader.selectId).val().match(/\S/) != null;
                }
                if ( input_ok && vitalHeader.dataItem == 'R' ) {
                    var selIdObj   = jQuery('#' + vitalHeader.selectId);
                    var selIdObj_1 = jQuery('#' + vitalHeader.selectId + '_1');
                    
                    var has_attributes = true;
                    if ( selIdObj.length   && selIdObj.val().match(/\S/)   == null ) has_attributes = false;
                    if ( selIdObj_1.length && selIdObj_1.val().match(/\S/) == null ) has_attributes = false;
                
                    if ( ! has_attributes ) errors.push( vitalHeader.name )
                }
            });

            return errors;

        }
    };

    window.VitalSigns.initialize();

    return window.VitalSigns;
});
