define(['vue', 'lib/stylesheets'], function(Vue, CSS) {
    CSS.load('modal');

    Vue.component('modal', {
        template: '<div class="modal-container" v-show="visible" v-on:keyup.esc="close">' +
            '<div class="modal-backdrop">' +
                '<div class="modal-main">' +
                    '<span class="modal-close" @click="close">X</span>' +
                    '<slot></slot>' +
                '</div>' +
            '</div>' +
        '</div>',
        data: function() {
            return {
                visible: false
            }
        },
        methods: {
            close: function() {
                this.visible = false;
                this.$emit('closed');
            },
            show: function() {
                this.visible = true;
            }
        },
        mounted: function() {
            var fcTop = parseInt($('#fixed_content').css('padding-top'));
            $('.modal-main').css("top", (fcTop + 10) + "px");
        },
    });
});