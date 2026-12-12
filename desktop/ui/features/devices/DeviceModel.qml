import QtQuick

QtObject {
    id: model
    required property var host
    property var found: []
    property bool scanning: false
    property bool pairing: false
    property var lamp: null
    property bool initializing: true
    function init() {
        host.request({
            op: "device"
        }, function (ok, result, msg) {
            initializing = false;
            if (!ok) {
                host.issue(() => qsTranslate("Main", "Could not read the selected device."), msg);
                return;
            }
            if (result) {
                lamp = result;
                preferences.remember(result);
                lightController.select(result.id, {});
                host.refresh();
            }
        });
    }
    function scan() {
        if (scanning || pairing || host.sending || host.syncing)
            return;
        scanning = true;
        host.request({
            op: "scan"
        }, function (ok, result, msg) {
            scanning = false;
            if (ok) {
                found = result || [];
                host.problem = "";
                if (!found.length)
                    host.issue(() => qsTranslate("Main", "No lights found. Open discovery in the Hue app and scan again."), "");
            } else
                host.issue(() => qsTranslate("Main", "Bluetooth scan failed."), msg);
        });
    }
    function choose(d, pair) {
        if (initializing || pairing || scanning || host.sending || host.syncing)
            return;
        pairing = true;
        host.request({
            op: pair ? "pair" : "select",
            device: d
        }, function (ok, result, msg) {
            pairing = false;
            if (ok) {
                lamp = d;
                preferences.remember(d);
                lightController.select(d.id, result);
                host.problem = "";
                host.page = 0;
            } else
                host.issue(() => qsTranslate("Main", "Could not connect. Check the system Bluetooth pairing."), msg);
        });
    }
}
