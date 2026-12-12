import QtQuick

QtObject {
    id: model
    required property var host
    property var rules: []
    property bool ruleBusy: false
    property int listVersion: 0
    readonly property var next: {
        let action = null;
        for (const rule of rules) {
            if (!rule.enabled)
                continue;
            for (const time of [rule.next, rule.nextOff]) {
                if (time && (!action || new Date(time) < new Date(action.at)))
                    action = {
                        at: time,
                        rule: rule,
                        closing: time === rule.nextOff
                    };
            }
        }
        return action;
    }
    function routines() {
        let generation = ++listVersion;
        host.request({
            op: "routines"
        }, function (ok, result, msg) {
            if (generation !== listVersion)
                return;
            if (ok)
                rules = result || [];
            else
                host.issue(() => qsTranslate("Main", "Could not load routines."), msg);
        });
    }
    function change(payload, done) {
        if (ruleBusy)
            return;
        ruleBusy = true;
        host.request(payload, function (ok, result, msg) {
            ruleBusy = false;
            if (ok) {
                host.problem = "";
                routines();
                if (done)
                    done();
            } else
                host.issue(() => qsTranslate("Main", "Could not update the routine."), msg);
        });
    }
}
