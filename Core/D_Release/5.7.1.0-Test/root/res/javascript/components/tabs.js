define(['vue', 'lib/stylesheets'], function(Vue, CSS) {
    CSS.load('tabs');

    Vue.component('tabs', {
        template: '<div class="tab-container">'+
            '<div class="tabs">' +
                '<ul>' +
                    '<li v-for="tab in tabs" :class="{active: tab.isActive}" v-show="tab.show">' +
                        '<a @click="selectTab(tab)">{{tab.name}}</a>' +
                    '</li>' +
                '</ul>' +
            '</div>' +
            '<div>' +
                '<slot></slot>' +
            '</div>' +
        '</div>',
        created: function() {
            this.tabs = this.$children;
        },
        data: function() {
            return {
                tabs: [],
            }
        },
        methods: {
            selectTab: function(selectedTab) {
                this.tabs.forEach(function(tab) {
                    tab.isActive = (tab.name == selectedTab.name);
                });
            },
            selectFirstTab: function() {
                this.tabs.forEach(function(tab, i) {
                    tab.isActive = i == 0;
                });
            }
        }
    });

    Vue.component('tab', {
        template: '<div class="tab" v-show="isActive"><slot></slot></div>',
        props: {
            name: { required: true },
            selected: { default: false },
            show: {default: true },
        },
        data: function() {
            return {
                isActive: this.selected,
            }
        },
    });
});