define(['vue', 'lib/stylesheets', 'directives/click-outside'], function(Vue, CSS) {
    CSS.load('dropdown');

    Vue.component('dropdown', {
        props: {
            options: {
                default: function() {
                    return [];
                }
            },
            label: "",
            selectedOptions: {
                default: function() {
                    return [];
                }
            },
            multiple: {
                type: Boolean,
            },
            other: ""
        },
        template: '<div class="dropdown"><label v-if="label">{{label}}</label>' +
            '<span class="dropdown-selected-list">' +
                '<span v-for="s in selected">{{s.text}}</span>' +
            '</span>' +
            '<div v-click-outside="closeList">' +
                '<span class="dropdown-container" @click="openList">' +
                    "{{selectedText || 'Select'}}" +
                '</span>' +
                '<div v-show="open" class="dropdown-options">' +
                    '<ul>' +
                        '<li v-for="(option, index) in options"' +
                            ':class="{active: isActive(index), ' + "'dropdown-option': true" + '}"' +
                            '@click="optionClick(option)"' +
                            '@mouseenter="updateCurrent(index)"' +
                        '>' +
                            '<a>{{ option.text }}</a>' +
                        '</li>' +
                    '</ul>' +
                    '<li v-if="other">' +
                        '<input>' +
                    '</li>' +
                '</div>' +
            '</div>' +
            '<select v-if="multiple" style="display:none;" :name="selectName" multiple="true">' +
                '<option v-for="so in selOpts" :value="so.value" :selected="selectedOptions.indexOf(so.value) > -1"></option>' +
            '</select>' +
        '</div>',
        created: function() {
            // TODO: handle multiple selected options
            if (this.selected && this.selectedOptions.length == 1 && this.selectedOptions[0]) {
                for (var i=0; i<this.options.length; i++){
                    var opt = this.options[i];
                    if (opt && opt.value == this.selectedOptions[0]) {
                        this.current = i;
                        this.selectedText = opt.text;
                        break;
                    }
                }
            }
        },
        methods: {
            updateCurrent: function(index) {
                this.current = index;
            },
            isActive: function(index) {
                return index === this.current;
            },
            openList: function() {
                this.open = true;
            },
            optionClick: function(option) {
                this.selectedText = option.text;
                this.closeList();
            },
            closeList: function() {
                this.open = false;
            },
        },
        data: function() {
            return {
                current: -1,
                open: false,
                selected: this.selectedOptions,
                selectedText: ""
            };
        },
    });
});