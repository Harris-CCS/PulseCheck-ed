define(['vue', 'lib/stylesheets', 'components/logo-pulsing'], function(Vue, CSS) {
    CSS.load('toast');

    var toastVue = new Vue({
        el: '#toaster',
        template: '<div class="toaster-container"><div class="toaster"><div v-for="item in items" :class="item.t">' +
            '<div v-if="item.t.indexOf(' + "'toast-wait'" +') > -1">' +
                '<logo-pulsing></logo-pulsing>' +
            '</div>' +
            '<div v-if="item.t.indexOf(' + "'toast-wait'" +') == -1">' +
                '<span class="toast-icon"></span>' +
                '{{item.m}}<span class="remover" @click="remove(item)"></span>' +
            '</div>' +
        '</div></div></div>',
        methods: {
            add: function(msg, theme) {
                if (!_.find(this.items, function(obj) {return obj.m === msg})) {
                    var key = Date.now() - Math.random();
                    var item = {m: msg, t: ['toast', theme, 'show'], key: key};
                    this.items.push(item);

                    if (theme != 'toast-wait') {
                        this.setRemoval(item);
                    }
                    return key;
                }
            },
            remove: function(item) {
                var i = this.items.indexOf(item)
                if (i >= 0) {
                    this.items.splice(i, 1);
                }
            },
            update: function(key, msg, theme) {
                var toastPos = this.findToastPosition(key);
                var t = this.items[toastPos];
                t.m = msg;
                t.t = theme;
                this.$set(this.items, toastPos, t);
                this.setRemoval(t);
            },
            findToastPosition: function(key) {
                var i = 0, len = this.items.length;
                for (i; i<len; i++) {
                    if (this.items[i].key == key) {
                        var t = this.items[i];
                        return i;
                    }
                }
            },
            setRemoval: function(item) {
                var self = this;
                setTimeout(function(){self.remove(item)},2500);
            }
        },
        data: function() {
            return {
                items: [],
            }
        },
    });

    return {
        install: function(_Vue, options) {
            _Vue.prototype.$toast = function() {};
            _Vue.prototype.$toast.success = function(msg) { toastVue.add(msg, 'toast-success') };
            _Vue.prototype.$toast.info = function(msg) { toastVue.add(msg, 'toast-info') };
            _Vue.prototype.$toast.warn = function(msg) { toastVue.add(msg, 'toast-warn') };
            _Vue.prototype.$toast.error = function(msg) { toastVue.add(msg, 'toast-error') };
            _Vue.prototype.$toast.wait = function() { return toastVue.add('', 'toast-wait') };
            _Vue.prototype.$toast.update = function(key, msg, theme) { toastVue.update(key, msg, ['toast', "toast-" + theme, "show"]) };
        },
    };
});