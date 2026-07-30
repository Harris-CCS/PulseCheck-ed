define(['vue', 'lib/stylesheets', 'underscore', 'directives/click-outside'], function(Vue, CSS, _) {
    CSS.load('super-search');
    CSS.load('icon');

    Vue.component('super-search', {
        props: {
            suggestions: Array,
            label: String,
            id: String,
            multiple: Boolean,
            selectedOptions: {
                type: Array,
                default: function() {
                    return [];
                }
            },
            selectedText: {
                type: String,
                default: ""
            },
            labelClass: {
                type: String,
                default: ""
            },
            wrapperClass: {
                type: String,
                default: ""
            },
            keepSearch: Boolean,
        },
        template: '<div class="super-search"><label v-show="label" :class="labelClass">{{label}}</label> ' +
            '<div :class="' + "['super-search-content-wrapper', this.wrapperClass]" + '">' +
                '<input class="super-search-searcher form-control medium" :name="id" placeholder="Search" autocomplete="off" type="text" v-model="search" ' +
                  '@keypress="updateValue($event.target.value)" @click="updateValue($event.target.value)" ' +
                  'v-click-outside="resetSearch" ' +
                  '@keydown.enter="enter($event)" ' +
                  '@keydown.down="down($event)" ' +
                  '@keydown.up="up($event)" ' +
                '>' +
                '<div v-show="open" class="super-search-results">' +
                    '<ul>' +
                        '<li v-show="search && !this.suggestions.length && waitedForResults">' +
                            '<a>No Results Found</a>' +
                        '</li>' +
                        '<li v-for="(suggestion, index) in suggestions"' +
                            ':class="{active: isActive(index), ' + "'super-search-result': true" + '}"' +
                            '@click="suggestionClick(suggestion)"' +
                            '@mouseenter="updateCurrent(index)"' +
                        '>' +
                            '<a><span class="main">{{ suggestion.display }}</span><span v-show="suggestion.extra" class="super-search-result-extra">{{ suggestion.extra }}</span><span v-for="icon in suggestion.icons" :class="[' + "'super-search-result-icon'" + ', icon]"></span></a>' +
                        '</li>' +
                    '</ul>' +
                '</div>' +
                '<select v-if="multiple" style="display:none;" :name="selectName" multiple="true">' +
                    '<option v-for="so in selOpts" :value="so.value" selected="true"></option>' +
                '</select>' +
                '<ul v-show="multiple">' +
                    '<li v-for="so in selOpts"><span class="super-search-selected"><span>{{so.display}}</span><span v-show="so.extra" class="super-search-selected-extra">{{ so.extra }}</span><span class="remover" @click="removeSelected(so)"></span></span></li>' +
                '</ul>' +
            '</div>' +
        '</div>',
        methods: {
            updateValue: function(value) {
                this.waitedForResults = false;
                this.search = value;
                if (!this.open) {
                    this.open = true;
                    this.current = 0;
                }
                this.$emit('input', value);
                var self = this;
                setTimeout(function(){self.waitedForResults = true;}, 5000);
            },
            enter: function(evt) {
                evt.preventDefault();
                this.$emit('select', this.suggestions[this.current]);
                this.resetSearch();
            },
            up: function(evt) {
                evt.preventDefault();
                if (this.current > 0) {
                    this.current--;
                }
            },
            down: function(evt) {
                evt.preventDefault();
                if (this.current < this.suggestions.length - 1) {
                    this.current++;
                }
            },
            updateCurrent: function(index) {
                this.current = index;
            },
            isActive: function(index) {
                return index === this.current;
            },
            suggestionClick: function(suggestion) {
                this.selOpts.push(suggestion);
                if (!this.multiple) {
                    this.search = suggestion.display;
                }
                this.$emit('select', suggestion);
                this.resetSearch();
            },
            resetSearch: function() {
                this.suggestions.splice(0, this.suggestions.length);
                this.open = false;
                waitedForResults = false;
                if (!this.keepSearch) {
                    this.search = '';
                }
            },
            removeSelected: function(option) {
                this.selOpts = this.selOpts.filter(function(opt) {
                    return opt !== option;
                });
            }
        },
        data: function() {
            return {
                current: 0,
                open: false,
                search: this.selectedText,
                waitedForResults: false,
                selectName: this.id + '_select',
                selOpts: this.selectedOptions,
            };
        },
    });
});