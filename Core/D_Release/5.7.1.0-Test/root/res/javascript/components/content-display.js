define(['vue', 'lib/stylesheets', 'plugins/toast'], function(Vue, CSS) {
    CSS.load('content-display');
    CSS.load('icon');

    Vue.component('content-display', {
        template: '<div class="content-display">'+
            '<div class="content-nav">' +
                '<ul>' +
                    '<li v-for="nav in navs" :class="{active: nav.isActive}" v-show="nav.show">' +
                        '<a @click="selectNav(nav)"><span :class="nav.icon"></span><span class="nav-label">{{nav.name}}</span></a>' +
                    '</li>' +
                '</ul>' +
            '</div>' +
            '<div class="content-main">' +
                '<slot></slot>' +
            '</div>' +
        '</div>',
        props: {
            vertical: {default: false},
        },
        created: function() {
            this.navs = this.$children;
        },
        data: function() {
            return {
                navs: [],
            }
        },
        methods: {
            selectNav: function(selectedNav) {
                this.navs.forEach(function(nav) {
                    nav.isActive = (nav.name == selectedNav.name);
                })
            },
        }
    });

    Vue.component('content-nav', {
        template: '<div class="content-main-section" v-show="isActive"><slot></slot></div>',
        props: {
            name: { required: true },
            selected: { default: false },
            show: {default: true },
            icon: {default: ""},
        },
        data: function() {
            return {
                isActive: this.selected,
            }
        },
    });
});