define(function(require) {
    var Vue = require('vue');
    var Mobile = require('apps/admin/mobile');
    var CSS = require('lib/stylesheets');
    var Validate = require('lib/validate');
    var vueAlert = require('plugins/alert');

    require('components/element-list');
    require('components/modal');
    require('components/form-normal');

    CSS.load('element-list');

    Vue.use(vueAlert);
    Vue.component('device-admin', {
        props: {
            id: { required: true }
        },
        template: '<div>' +
            '<logo-pulsing v-show="needList"></logo-pulsing>' +
            '<element-list elementName="device" :elements="listItems" @elementSelected="editDevice" @readyToRemove="removeDevice" :columns="deviceCols"></element-list>' +
            '<modal ref="modal">' +
                '<form-normal :id="modalFormId" :fields="formFields" @submitted="updateDevice" button="Edit" @cancelled="closeModal"></form-normal>' +
            '</modal>' +
        '</div>',
        data: function() { return {
            listItems: [],
            modalFormId: this.id + "-modal-form",
            formFields: [],
            currentDevice: '',
            needList: true,
            deviceCols: [
                {header: 'Device Name', field: 'FriendlyName'},
                {header: 'Device ID', field: 'DeviceId'},
                {header: 'OS', field: 'OS'},
                {header: 'OS Version', field: 'OSVersion'},
                {header: 'Manufacturer', field: 'Manufacturer'},
                {header: 'Model', field: 'Model'},
                {header: 'Authorized', field: 'IsAuthorized', type: 'valid'},
                {header: 'Remove', type: 'delete'},
            ],
        };},
        created: function() {
            Mobile.getDevices(this.replaceList);
        },
        methods: {
            editDevice: function(device) {
                this.resetModal();
                this.updateFormFields(device);
                this.currentDevice = device;
            },
            removeDevice: Mobile.removeDevice,
            resetModal: function() {
                this.formFields.splice(0, this.formFields.length);
                this.$refs.modal.show();
            },
            updateFormFields: function(device) {
                var updatedFields = [
                    {meta:{name:'deviceid', type: 5, display: "Device ID"}, data: device.DeviceId},
                    {meta:{name:'friendlyname', type: 3, validate: Validate.isNotBlank, display: "Device Name"}, data: device.FriendlyName},
                    {meta:{name:'authorized', type: 1, display: "Authorized"}, data: device.IsAuthorized},
                ];

                var i = 0, len = updatedFields.length;
                for (i; i<len; i++) {
                    this.$set(this.formFields, i, updatedFields[i]);
                }
            },
            addDeviceToList: function(newDevice) {
                this.listItems.push(newDevice);
            },
            sortDevices: function() {
                this.listItems.sort(function(a,b) {
                    return (a.FriendlyName).localeCompare(b.FriendlyName);
                });
            },
            updateDevice: function(formId) {
                var $form = $('#' + formId);
                var deviceInfo = this.currentDevice;
                deviceInfo.FriendlyName = $form.find('input[name=friendlyname]').val();
                deviceInfo.IsAuthorized = $form.find('input[name=authorized]').is(':checked');

                Mobile.updateDevice(deviceInfo);
                var i = 0, len = this.listItems.length;
                for (i; i<len; i++) {
                    if (this.listItems[i].DeviceId === this.currentDevice.DeviceId){
                        this.$set(this.listItems, i, deviceInfo);
                        break;
                    }
                }

                this.$refs.modal.close();
            },
            replaceList: function(newListItems) {
                this.needList = false;
                var i = 0, len = newListItems.length;
                for (i; i<len; i++) {
                    this.addDeviceToList(newListItems[i]);
                }
                this.sortDevices();
            },
            closeModal: function() {
                this.$refs.modal.close();
            }
        }
    });
});