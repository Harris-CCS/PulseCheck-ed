define(['vue', 'lib/stylesheets', 'lib/validate'], function(Vue, CSS, Validate) {
    CSS.load('form');

    Vue.component('form-normal', {
        props: {
            fields: {required:true},
            id: {required:false},
            button: {required:false},
            'show-cancel': {required:false, default:true, type: Boolean},
            autocomplete: {required:false, default:false},
        },
        template: '<div class="form-wrapper">' +
            '<form class="form" name="form" :id="id">' +
                '<div v-for="formField in formFields">' +
                    '<div v-if="formField.meta.type === 1" class="form-group">' +
                        '<label :for="formField.meta.type">' +
                            '{{formField.meta.display}}' +
                            '<input type="checkbox" ' +
                               ':name="formField.meta.name" ' +
                               '@click="fieldChanged" ' +
                               'v-model="formField.data">' +
                        '</label>' +
                    '</div>' +
                    '<div v-if="formField.meta.type === 2" class="form-group">' +
                        '<label :for="formField.meta.type">{{formField.meta.display}}</label>' +
                        '<span class="pull-right label-small label-danger"' +
                            'v-show="formField.isInvalid">{{formField.meta.display}} must be a valid email</span>' +
                        '<span class="pull-right label-small label-danger"' +
                            'v-show="formField.isEmpty">{{formField.meta.display}} is required</span>' +
                        '<input type="email" ' +
                            ':autocomplete="autocomplete" ' +
                            ':name="formField.meta.name" ' +
                            ':placeholder="formField.meta.display" ' +
                            'class="form-control" ' +
                            '@input="fieldChange(formField)" ' +
                            'v-model="formField.data">' +
                    '</div>' +
                    '<div v-if="formField.meta.type === 3" class="form-group">' +
                        '<label :for="formField.meta.name">{{formField.meta.display}}</label>' +
                        '<span class="pull-right label-small label-danger"' +
                            'v-show="formField.isInvalid">{{formField.meta.display}} is required</span>' +
                        '<input type="text" ' +
                            ':autocomplete="autocomplete" ' +
                            ':name="formField.meta.name" ' +
                            ':placeholder="formField.meta.display" ' +
                            'class="form-control" ' +
                            '@input="fieldChange(formField)" ' +
                            'v-model="formField.data">' +
                    '</div>' +
                    '<div v-if="formField.meta.type === 4" class="form-group" style="display:none;">' +
                        '<input type="hidden" ' +
                            ':name="formField.meta.name" ' +
                            'v-model="formField.data">' +
                    '</div>' +
                    '<div v-if="formField.meta.type === 5" class="form-group">' +
                        '<label :for="formField.meta.name">{{formField.meta.display}}</label>' +
                        '<br>' +
                        '<div class="form-control">{{formField.data}}</div>' +
                        '<input type="hidden" ' +
                            ':name="formField.meta.name" ' +
                            'v-model="formField.data">' +
                    '</div>' +
                    '<div v-if="formField.meta.type === 6" class="form-group">' +
                        '<label :for="formField.meta.name">{{formField.meta.display}}</label>' +
                        '<input type="password" ' +
                            ':placeholder="formField.meta.display" ' +
                            'class="form-control" ' +
                            'v-model="formField.data">' +
                    '</div>' +
                    '<div v-if="formField.meta.type === 6" class="form-group">' +
                        '<label :for="formField.meta.name + ' + "'-confirm'" + '">{{"' + 'Confirm' + ' " + formField.meta.display}}</label>' +
                        '<span class="pull-right label-small label-danger"' +
                            'v-show="formField.isInvalid">Confirmation {{formField.meta.display}} must match {{formField.meta.display}}</span>' +
                        '<input type="password" ' +
                            ':name="formField.meta.name" ' +
                            ':placeholder="formField.meta.display" ' +
                            'class="form-control" ' +
                            '@input="fieldChange(formField)" ' +
                            'v-model="formField.data2">' +
                    '</div>' +
                '</div>' +
                '<div class="form-group">' +
                    '<button type="button" class="btn btn-normal pull-left" :disabled="isDisabled" @click="submitted">{{button}}</button>' +
                    '<button v-show="showCancel" type="button" class="btn btn-bad pull-right" @click="cancel">Cancel</button>' +
                '</div>' +
            '</form>' +
        '</div>',
        methods: {
            validate: function(formField) {
                var validationFunc = formField.meta.validate || Validate.default;
                formField.isInvalid = !validationFunc(formField.data, formField.data2);
                return formField.isInvalid;
            },
            fieldChanged: function() {
                this.noChangedFields = false;
                this.setDisabled();
            },
            fieldChange: function(formField) {
                this.noChangedFields = false;
                this.setDisabled();
                this.validate(formField);
            },
            submitted: function() {
                this.$emit('submitted', this.id);
            },
            cancel: function() {
                this.resetForm();
                this.$emit('cancelled');
            },
            resetForm: function() {
                this.noChangedFields = true;
                this.isDisabled = true;
            },
            validateAll: function() {
                var allValid = true;
                for (var i=0; i < this.fields.length; i++) {
                    allValid = allValid && !this.validate(this.fields[i]);
                }
                return allValid;
            },
            setDisabled: function() {
                var disable = true;
                if (!this.noChangedFields) {
                    disable = !this.validateAll();
                }
                this.isDisabled = disable;
            }
        },
        mounted: function() {
            this.validateAll();
        },
        data: function() { return {
            formFields: this.fields,
            noChangedFields: true,
            isDisabled: true,
        }},
    });
});