var denyApp;

require(['jquery'], function($){
	$("table.grid").on("change", 'select[name="action"]', function(){
		var $this = $(this);
		var optVal = $this.find('option:selected').val();
		if (optVal == "d") {
			denyRefill($this.data('ibex'), $this.data('refillid'));
		}
		else if (optVal == "a") {
			approveRefill($this.data('ibex'));
		}
	})
	// Handle the fact we have patient-specific and non-patient-specific rows
	.on("click", "tr.data_row1, tr.data_row0", function() {
		var currentSel = $(".urgency_highlight");
		var $this = $(this);
		if (currentSel.length && currentSel.attr('id') != $this.attr('id')) {
			currentSel.addClass(currentSel.attr('oldClass')).removeClass("urgency_highlight");
			var ibexSel = $this.find('input[name=ibex]:radio');
			if (!ibexSel.length) {
				currentSel.find('input[name=ibex]:radio').attr('checked', false);
				currentPatient = {};
				swap_links(ajax_links, {});
				swap_links(swappable_links, {});
			}
		}
	});

	makeVue();
});

function approveRefill(ibex) {
	window.location.href = "ibex07.ibx?p=" + ibex + "&change_tab=8";
}

function denyRefill(ibex, notificationId) {
	if (!denyApp) {
		makeVue();
	}
	denyApp.ibex = ibex;
	denyApp.notificationId = notificationId;
	denyApp.showModal();
}

function makeVue() {
	require(['vue', '../../res/javascript/components/modal', '../../res/javascript/components/element-list'], function(Vue) {
		denyApp = new Vue({
			el: "#denier",
			template: '<modal ref="modal" @closed="closeModal"><div class="th font-medium centered">Select a reason to deny</div><element-list ref="reasonList" :noHeaders="true" :radios="true" @elementSelected="selectReason" :elements="reasons" :columns="listInfo"></element-list><div class="centered"><button :disabled="disableSubmit" @click="denyRefill" class="btn btn-normal">Deny</button></div></modal>',
			data: {
				ibex: '',
				notificationId: '',
				listInfo: [
					{field:'text'}
				],
				reasons: [
					{val: "AA", text: "Patient unknown to the prescriber"},
					{val: "AB", text: "Patient never under prescriber care"},
					{val: "AC", text: "Patient no longer under prescriber care"},
					{val: "AD", text: "Patient has requested refill too soon"},
					{val: "AE", text: "Medication never prescribed for patient"},
					{val: "AF", text: "Patient should contact prescriber first"},
					{val: "AG", text: "Refill not appropriate"},
					{val: "AM", text: "Ask patient to call for appointment"},
					{val: "AN", text: "Prescriber not associated with this practice"},
					{val: "AP", text: "Request already responded to by other means"},
					{val: "N",  text: "New prescription to follow"}
				],
				disableSubmit: true
			},
			methods: {
				showModal: function() {
					this.$refs.modal.show();
				},
				selectReason: function() {
					this.disableSubmit = false;
				},
				closeModal: function() {
					this.ibex = '';
					this.notificationId = '';
					this.$refs.reasonList.selectedElement = undefined;
				},
				denyRefill: function() {
					var self = this;
					$.ajax({
				        url: '/pcng/api/erx/send',
				        type: 'POST',
				        data: JSON.stringify({
				        	prescriptions: [
				        		{notificationID: self.refillId, action: "refill_deny", changeCode: self.$refs.reasonList.selectedElement.val, drug: {}}
				        	]
				        }),
				        contentType: 'application/json',
				        crossDomain: true,
				        xhrFields: {
				          withCredentials: true
				        },
				        cache: false,
				        success: function(response){alert(response);},
				        error: function(response) {
				        	alert("error: " + response);
				        }
				      });
					this.$refs.modal.close();
				}
			}
		});
	});
}