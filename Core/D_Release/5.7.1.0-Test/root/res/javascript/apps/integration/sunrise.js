define(function(require) {
    var Vue = require('vue');
    var Mobile = require('apps/admin/mobile');
    var Validate = require('lib/validate');
    var $ = require('jquery');

    require('components/modal');
    require('components/element-list');
    require('components/super-search');
    require('components/tabs');
    require('components/form-normal');
    require('components/logo-pulsing');

    require('../../../assets/fhir/fhir-client');
    var demo = {
        serviceUrl: bootstrappedData.fhirServiceUrl,
        patientId: 385800201,//currentPatient.MRN,
        auth: {
            type: 'Bearer'
        }
    };

    FHIR.oauth2.authorize({
        client: {
            client_id: bootstrappedData.fhirClientId,
            scope: "patient/*.read launch online_access openid profile",
        },
        server: bootstrappedData.fhirServiceUrl,
    });

    FHIR.oauth2.ready(function(smart){
        var pq = smart.patient.read();

        pq.then(function(p) {
            var name = p.name[0];
            var formatted = name.given.join(" ") + " " + name.family.join(" ");
            $("#patient_name").text(formatted);
        });

        smart.patient.api.search({type: "MedicationOrder", query: {patient: demo.patientId}
        }).then(function(r){
            r.data.entry.forEach(function(re) {
                var rx = re.resource;
                var row = $("<li> " + rx.medicationCodeableConcept.text + "</li>");
                $("#med_list").append(row);
            });
        });
    });

    Vue.component('account-admin', {
        props: {
            id: { required: true }
        },
        template: '<div style="passing-bottom:45px;">' +
            '<logo-pulsing v-show="needList"></logo-pulsing>' +
            '<element-list elementName="account" :elements="listItems" @elementSelected="editAccount" @readyToRemove="removeAccount" :columns="accountCols"></element-list>' +
            '<button class="btn btn-normal btn-fixed-bottom" @click="createAccount">Create Account</button>' +
            '<modal ref="modal" @closed="afterCloseModal">' +
                // '<iframe :src="launchFhirServiceUrl"></iframe>' +
                // '<object :data="launchFhirServiceUrl"><embed :src="launchFhirServiceUrl"></embed></object>' +
            '</modal>' +
        '</div>',
        data: function() { return {
            launchFhirServiceUrl: "fhir_launch.html?iss=" + encodeURI(bootstrappedData.fhirServiceUrl),
            listItems: [],
            modalFormId: this.id + "-modal-form",
            formFields: [],
            userElements: [],
            isValid: false,
            editingAccount: false,
            currentAccount: '',
            needList: true,
            searchedUsers: [],
            userCols: [
                {header: 'Name', field: 'FullName'},
                {header: 'Site', field: 'SiteName'},
                {header: 'Initials', field: 'Initials'},
                {header: 'Remove', type: 'delete'},
            ],
            accountCols: [
                {header: 'Name', field: 'FullName'},
                {header: 'Email', field: 'Email'},
                {header: 'Remove', type: 'delete'},
            ],
        };},
        computed: {
            buttonLabel: function() {
                return this.editingAccount ? 'Edit' : 'Add';
            }
        },
        mounted: function() {
        },
        methods: {
            editAccount: function(account) {
                this.editingAccount = true;
                this.resetModal();
                this.updateFormFields(account);
                this.currentAccount = account;

                var self = this;
                this.userElements = [];
                Mobile.getUsers(account.ID, this.addUsers);
            },
            addUsers: function(users) {
                var i = 0, len = users.length, currentUserCnt = this.userElements.length;
                for (i; i<len; i++) {
                    this.$set(this.userElements, i + currentUserCnt, users[i]);
                }
            },
            resetModal: function() {
                this.formFields.splice(0, this.formFields.length);
                this.userElements.splice(0, this.userElements.length);
                this.searchedUsers.splice(0, this.searchedUsers.length);
                this.modalVisible = true;
                this.$refs.modal.show();
                this.currentAccount = {};
                this.$refs.tabs.selectFirstTab();
            },
            createAccount: function() {
                this.editingAccount = false;
                this.resetModal();
                this.updateFormFields();
            },
            resetPassword : function() {
                Mobile.resetPassword(this.currentAccount);
            },
            resendAuthorization: function() {
                Mobile.resendDeviceAuthorization(this.currentAccount);
            },
            addAccountToList: function(newAccount) {
                this.convertAccountForDisplay(newAccount);
                this.listItems.push(newAccount);
            },
            convertAccountForDisplay: function(account) {
                account.FullName = account.FullName || account.LastName + ", " + account.FirstName;
            },
            sortAccounts: function() {
                this.listItems.sort(function(a,b) {
                    return (a.LastName + " " + a.FirstName).localeCompare(b.LastName + " " + b.FirstName);
                });
            },
            updateFormFields: function(account) {
                account = account || {};

                var updatedFields = [
                    {meta:{name:'firstname', type: 3, validate: Validate.isNotBlank, display: "First Name"}, data: account.FirstName},
                    {meta:{name:'lastname', type: 3, validate: Validate.isNotBlank, display: "Last Name"}, data: account.LastName},
                    {meta:{name:'email', type: 2, validate: Validate.isEmailAddress, display: "Email"}, data: account.Email},
                    {meta:{name:'accountid', type: 4}, data: account.ID},
                ];

                var i = 0, len = updatedFields.length;
                for (i; i<len; i++) {
                    this.$set(this.formFields, i, updatedFields[i]);
                }
            },
            updateAccount: function(formId) {
                var $form = $('#' + formId);
                var accountInfo = {
                    Email: $form.find('input[name=email]').val(),
                    LastName: $form.find('input[name=lastname]').val(),
                    FirstName: $form.find('input[name=firstname]').val(),
                };

                var accountId = this.currentAccount.ID;
                if (!accountId) {
                    var self = this;
                    Mobile.createAccount(accountInfo, function(newAccountInfo) {
                        self.convertAccountForDisplay(newAccountInfo);
                        self.listItems.push(newAccountInfo);
                        self.sortAccounts();
                    });
                }
                else {
                    accountInfo.ID = accountId;
                    Mobile.updateAccount(accountInfo);
                    var i = 0, len = this.listItems.length;
                    for (i; i<len; i++) {
                        if (this.listItems[i].ID === accountId){
                            this.convertAccountForDisplay(accountInfo);
                            this.$set(this.listItems, i, accountInfo);
                            break;
                        }
                    }
                }
                this.$refs.modal.close();
            },
            replaceList: function(newListItems) {
                this.needList = false;
                var i = 0, len = newListItems.length;
                for (i; i<len; i++) {
                    this.addAccountToList(newListItems[i]);
                }
                this.sortAccounts();
            },
            removeUser: function(user) {
                Mobile.removeUser(this.currentAccount, user.UserNum);
            },
            removeAccount: Mobile.removeAccount,
            searchUsers: function(name) {
                var self = this;
                Mobile.searchUsers(this.currentAccount, name, function(results){
                    var i = 0, len = results.length, curLen = self.searchedUsers.length;
                    for (i; i<len; i++) {
                        var res = results[i];
                        res.display = res.LastName + ", " + res.FirstName + ' (' + res.SiteName + ')';
                        self.$set(self.searchedUsers, i, res);
                    }
                    if (curLen > len) {
                        self.searchedUsers.splice(len, curLen);
                    }
                });
            },
            addAccountUser: function(user) {
                this.addUsers([user]);
                Mobile.addAccountUser(this.currentAccount, user);
            },
            closeModal: function() {
                this.$refs.modal.close();
                this.afterCloseModal();
            },
            afterCloseModal: function() {
                this.$refs.form.resetForm();
                this.$refs.tabs.selectFirstTab();
            }
        }
    });
});