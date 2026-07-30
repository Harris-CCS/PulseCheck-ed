define(function(require) {
    var CSS = require('lib/stylesheets');
    CSS.load('element-list');

    var Vue = require('vue');
    Vue.use(require('plugins/alert'));

    Vue.component('element-list', {
        props: {
            elements: {
                required: true
            },
            columns: {
                default: function() {
                    return [];
                }
            },
            elementName: {
                default: function() {
                    return 'entry';
                }
            },
            radios: {
                default: function() {
                    return false;
                }
            },
            noHeaders: {
                default: function() {
                    return false;
                }
            },
        },
        template: '<div class="element-list-container">' +
            '<ul class="element-list">' +
                '<li v-show="showHeaders" class="header">' +
                    '<a v-for="col in columns" @click="sortByCol(col)">' +
                        '<span class="element-header">{{col.header}}<span :class="clazz(col)"></span></span>' +
                    '</a>' +
                '</li>' +
                '<li v-for="(e, index) in elements" @click="selected(e)" :class="isSelected(e)">' +
                    '<input v-show="radios" type="radio" name="elementName" :checked="isSelected(e)">' +
                    '<a v-for="col in columns"><element-list-col-display :elementName="elementName" :column="col" :element="e" :row-index="index"></element-list-col-display></a>' +
                '</li>' +
            '</ul>' +
        '</div>',
        computed: {
            showHeaders: function() {
                return !this.noHeaders && this.elements.length > 0;
            }
        },
        methods: {
            clazz : function(col) {
                return {
                    'sort': col.header != this.sortedCol && col.type != 'delete',
                    'sort-desc': col.header == this.sortedCol && this.sortedDir == -1,
                    'sort-asc': col.header == this.sortedCol && this.sortedDir != -1
                };
            },
            selected: function(element) {
                this.selectedElement = element;
                this.$emit('elementSelected', element);
            },
            isSelected: function(element) {
                return element == this.selectedElement ? "selected" : "";
            },
            sortByCol: function(col) {
                this.sortedDir = col.header == this.sortedCol ? -1 * this.sortedDir : 1;
                var dir = this.sortedDir;
                if (col.type == "valid") {
                    this.elements.sort(function(a,b) {
                        return ((a[col.field]-b[col.field]) * dir);
                    });
                }
                else {
                    this.elements.sort(function(a,b) {
                        if (col.field) {
                            var compared = (a[col.field]).localeCompare(b[col.field]);
                            return compared * dir;
                        }
                    });
                }
                this.sortedCol = col.header;
            },
        },
        data: function() {
            return {
                sortedCol: "",
                sortedDir: 1,
                selectedElement: undefined
            };
        },
    });
    Vue.component('element-list-col-display', {
        props: {
            element: {
                type: Object,
                required: false,
                default: function() {
                    return {};
                }
            },
            column: {
                required: true
            },
            rowIndex: {
                required: true
            },
            elementName: {
                required: true
            }
        },
        template: '<span :class="classes" @click="clicker">{{display}}</span>',
        computed: {
            display: function() {
                var ct = this.column.type;
                return ct == "valid" || ct == "delete" ? '' : this.element[this.column.field];
            },
            classes: function() {
                var ct = this.column.type;
                var elemClass = "";
                if (ct == "valid") {
                    elemClass = this.element[this.column.field] ? "icon-mark-ok" : "icon-deny";
                }
                else if (ct == "delete") {
                    elemClass = "icon-trash";
                }
                else {
                    elemClass = "element-text";
                }
                return elemClass;
            }
        },
        methods: {
            clicker: function(event) {
                var ct = this.column.type;
                if (ct == "delete") {
                    event.stopPropagation();
                    var self = this;
                    this.$alert('Are you sure you want to remove this ' + this.elementName + '?', function() {
                        self.$parent.$emit('readyToRemove', self.element);
                        self.$parent.elements.splice(self.rowIndex, 1);
                    });
                }
                else if (this.column.click) {
                    this.$parent.$emit(this.column.click, this.element, this.rowIndex);
                }
            }
        },
    });
});