define(['lib/stylesheets'], function(CSS) {
    CSS.load('alert');
    CSS.load('button');

    return { 
        install: function(Vue) {
            Object.defineProperty(Vue.prototype, '$alert', {
                get: function() {
                    return function(message, confirmFunc, position) {
                        new Vue({
                            el: document.createElement('div'),
                            template: '<div class="alert-wrapper">' +
                                '<div class="alert-modal"></div>' +
                                '<div class="alert-box">' +
                                    '<div class="alert-message">{{message}}</div>' +
                                    '<div class="alert-buttons">' +
                                        '<button type="button" class="btn btn-normal pull-left" @click="confirm">Confirm</button>' +
                                        '<button type="button" class="btn btn-bad pull-right" @click="cancel">Cancel</button>' +
                                    '</div>' +
                                '</div>' +
                            '</div>',
                            methods: {
                                confirm: function(){
                                    if (confirmFunc) {
                                        confirmFunc();
                                    }
                                    this.$destroy();
                                },
                                cancel: this.$destroy,
                            },
                            data: function() {
                                return {
                                    message: message,
                                };
                            },
                            beforeDestroy: function() {
                                document.body.removeChild(this.$el);
                            },
                            mounted: function() {
                                document.body.appendChild(this.$el);
                            }
                        });
                    };
                }
            });
        },
    }
});