define(function(require) {
    var Vue = require('vue');
    var $ = require('jquery');

    var Mobile = require('apps/admin/mobile');
    var Validate = require('lib/validate');

    require('signalr.hubs');
    $.connection.hub.url = bootstrappedData.apiUrl + '/signalr/';

    Vue.component('notifications', {
        props: {
        },
        template: '<div style="passing-bottom:45px;">' +
            '<ul>' +
                '<li v-for="list">' +

                '</li>' +
            '</ul>' +
        '</div>',
        data: function() { return {
            list: [],
        };},
        computed: {

        },
        created: function() {

        },
        methods: {
            addNotifications: function(notifications) {
                this.list.concat(notifications);
            }
        },
        mounted: function() {
            var self = this;

            var hub = this.notificationHub = $.connection.NotificationHub;
            hub.client.addNotification = this.addNotifications;
            $.connection.hub.start().done(function () {
                hub.server.getNotifications();
            })
        }
    });
});