define(function(require) {
    var Vue = require('vue');
    var $ = require('jquery');

    var Complaint = {
        makeDisplay: function(complaintId, complaintText, complaintHidden) {
            new Vue({
              el: '#' + complaintId,
              methods: {
                searchComplaints: function(search) {
                    var self = this;

                    $.ajax({
                        url: '/pcng/api/complaints?returnIcd=true&resultLimit=200&name=' + search,
                        type: 'GET',
                        contentType: 'application/json',
                        cache: true,
                    }).done(function(results) {
                        var i = 0, newPos = 0, len = results.length, curLen = self.searchedComplaints.length;
                        for (i; i<len; i++) {
                            var res = results[i];
                            res.display = res.value;
                            if (res.meta == "High risk") {
                                res.icons = ["icon-critical"];
                            }
                            self.$set(self.searchedComplaints, newPos, res);
                            newPos++;
                        }
                        if (curLen > len) {
                            self.searchedComplaints.splice(len, curLen);
                        }
                    });
                },
                selectComplaint: function(complaint) {
                    this.hidden = complaint.key;
                }
              },
              template: '<div style="display:inline-block"><super-search style="display:inline-block" keep-search :selected-text="selectedText" :suggestions="searchedComplaints" @select="selectComplaint" @input="searchComplaints" :id="id" label-class="title_info label" wrapper-class="fixed_select"></super-search>' +
                '<input type="hidden" name="complaint_disp" :value="hidden"></div>',
              data: function() {
                return {
                  searchedComplaints: [],
                  selectedText: complaintText,
                  id: complaintId,
                  hidden: complaintHidden,
                };
              }
            });
        },
    };

    return Complaint;
});