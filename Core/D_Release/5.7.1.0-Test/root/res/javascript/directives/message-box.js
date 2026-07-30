define(function(require) {
    var _utilities = require('./utilities');

    var _constants = require('./constants');

    var Directives = function Directives(Vue) {
        Object.defineProperties(this, {
            Vue: { get: function get() {
                    return Vue;
                } },
            confirmDefinition: {
                get: this.defineConfirm
            }
        });
    };

    Directives.prototype.getConfirmMessage = function (binding) {
        if (binding.value && binding.value.message) {
            return binding.value.message;
        }
        return typeof binding.value === 'string' ? binding.value : null;
    };

    Directives.prototype.getOptions = function (binding) {
        var options = binding.value || {};

        delete options['ok'];
        delete options['cancel'];

        if (binding.arg && _constants.CONFIRM_TYPES.hasOwnProperty(binding.arg.toUpperCase())) {
            options.type = _constants.CONFIRM_TYPES[binding.arg.toUpperCase()];
        }

        return options;
    };

    Directives.prototype.getThenCallback = function (binding, el) {
        if (binding.value && binding.value.ok) {
            return binding.value.ok;
        } else {
            return function () {
                // Unbind to allow original event
                el.removeEventListener('click', el.VuejsDialog.clickHandler, true);
                // Trigger original event
                (0, _utilities.clickNode)(el);
                // Re-bind listener
                el.addEventListener('click', el.VuejsDialog.clickHandler, true);
            };
        }
    };

    Directives.prototype.getCatchCallback = function (binding) {
        if (binding.value && binding.value.cancel) {
            return binding.value.cancel;
        }
        return _utilities.noop;
    };

    Directives.prototype.clickHandler = function (event, el, binding) {
        event.preventDefault();
        event.stopImmediatePropagation();

        var options = this.getOptions(binding);
        var confirmMessage = this.getConfirmMessage(binding);
        var thenCallback = this.getThenCallback(binding, el);
        var catchCallback = this.getCatchCallback(binding);

        this.Vue.dialog.confirm(confirmMessage, options).then(thenCallback).catch(catchCallback);
    };

    Directives.prototype.defineConfirm = function () {
        var _this = this;

        var DirectiveDefinition = {};

        DirectiveDefinition.bind = function (el, binding) {
            el.VuejsDialog = el.VuejsDialog || {};

            el.VuejsDialog.clickHandler = function (event) {
                return _this.clickHandler(event, el, binding);
            };

            el.addEventListener('click', el.VuejsDialog.clickHandler, true);
        };

        DirectiveDefinition.unbind = function (el) {
            el.removeEventListener('click', el.VuejsDialog.clickHandler, true);
        };

        return DirectiveDefinition;
    };

    return Directives;
});