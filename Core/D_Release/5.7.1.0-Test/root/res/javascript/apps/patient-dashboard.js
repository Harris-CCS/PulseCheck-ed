define(function(require) {
    var Vue = require('vue');
    var Validate = require('lib/validate');
    require('components/modal');
    require('components/element-list');
    require('components/logo-pulsing');

    Vue.component('patient-dashboard', {
        props: {
        },
        template: '<div style="passing-bottom:45px;">' +
            '<logo-pulsing v-show="needList"></logo-pulsing>' +
            '<element-list elementName="beds" :elements="sortedPatients" @elementSelected="loadPatient" :columns="bedCols"></element-list>' +
            '<modal ref="modal" @closed="afterCloseModal">' +
                '<div style="background-color:blue;color:white; width:400px;font-size:24px;padding:10px;">' +
                    '<div>Your name is {{currentPatient.DisplayName}}</div>' +
                    '<br>' +
                    '<div v-for="p in currentPatient.Providers">' +
                        '<span v-if="p.User">Your {{p.Role.Description}} is {{p.User.Initials}}</span>' +
                    '</div>' +
                    '<br>' +
                    '<div v-for="c in currentPatient.Comments">' +
                        '<span>Comment: {{c.Text}} </span>' +
                    '</div>' +
                // '<tabs ref="tabs">' +
                //     '<tab name="Master Account" selected="true">' +
                //         '<form-normal ref="form" :id="modalFormId" :fields="formFields" :button="buttonLabel" @submitted="updateAccount" @cancelled="closeModal"></form-normal>' +
                //     '</tab>' +
                //     '<tab name="PulseCheck Users" :show="editingAccount">' +
                //         '<element-list elementName="user mapping" :elements="userElements" @readyToRemove="removeUser" :columns="userCols"></element-list>' +
                //         '<super-search label="PulseCheck User" :suggestions="searchedUsers" @input="searchUsers" @select="addAccountUser"></super-search>' +
                //     '</tab>' +
                //     '<tab name="Authentication" :show="editingAccount">' +
                //         '<div class="form-group">Use the following button to reset the account\'s password<br>' +
                //         '<button class="btn btn-normal" @click="resetPassword">Reset Password</button></div>' +
                //         '<div class="form-group">Use the following button to send a device authorization e-mail<br>' +
                //         '<button class="btn btn-normal" @click="resendAuthorization">Send Authorization Email</button></div>' +
                //     '</tab>' +
                // '</tabs>' +
                '</div>' +
            '</modal>' +
        '</div>',
        data: function() { return {
            token: "",
            mtb: {},
            sortedPatients: [],
            needList: true,
            bedCols: [
                {header: 'Dept', field: 'Department'},
                {header: 'Area', field: 'Ward'},
                {header: 'Bed', field: 'Bed'},
            ],
            currentPatient: {},
        };},
        computed: {
            buttonLabel: function() {
                return this.editingAccount ? 'Edit' : 'Add';
            }
        },
        created: function() {this.logInToApi();},
        methods: {
            logInToApi: function() {
                var self = this;
                $.ajax({
                    url: '/api/auth/login',
                    type: 'POST',
                    contentType: 'application/json',
                    crossDomain: true,
                    cache: false,
                    data: JSON.stringify({UserName:'gma', 'Password':'gma'}),
                    success: function(resp) {
                        token = resp.access_token;
                        $.ajax({
                            url: '/api/auth/site',
                            type: 'POST',
                            contentType: 'application/json',
                            crossDomain: true,
                            cache: false,
                            data: JSON.stringify({siteId:5}),
                            beforeSend: function (xhr) {
                                xhr.setRequestHeader("Authorization", "Bearer " + token);
                            },
                            success: function() {
                                self.getPatientList();
                            },
                            error: function(response) {
                              alert("Could not get list of master accounts.");
                            }
                        });
                    },
                    error: function(response) {
                      alert("Could not get list of master accounts.");
                    }
                });
            },
            getPatientList: function() {
                var self = this;
                $.ajax({
                    url: '/api/v1/site/department/ED/trackingboard',
                    type: 'GET',
                    contentType: 'application/json',
                    crossDomain: true,
                    cache: false,
                    beforeSend: function (xhr) {
                        xhr.setRequestHeader("Authorization", "Bearer " + token);
                    },
                    success: function(resp) {
                        self.mtb = resp;

                        self.sortedPatients = resp.Patients;
                        self.sortedPatients.sort(function(a, b) {
                            var x = a.Ward.toLowerCase();
                            var y = b.Ward.toLowerCase();
                            if (x < y) {return -1;}
                            if (x > y) {return 1;}
                            return 0;
                        });
                        self.needList = false;
                    },
                    error: function(response) {
                      alert("Could not get list of master accounts.");
                    }
                });
            },
            loadPatient: function(patient) {
                var self = this;
                $.ajax({
                    url: '/api/patient/' + patient.Ibex + '?expand=*all',
                    type: 'GET',
                    contentType: 'application/json',
                    crossDomain: true,
                    cache: false,
                    beforeSend: function (xhr) {
                        xhr.setRequestHeader("Authorization", "Bearer " + token);
                    },
                    success: function(resp) {
                        self.currentPatient = resp;
                        self.$refs.modal.show();
                    },
                    error: function(response) {
                      alert("Could not get list of master accounts.");
                    }
                });
            },
            afterCloseModal: function() {
                this.currentPatient = {};
            }
        }
    });
});