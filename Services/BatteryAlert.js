.pragma library

// When to warn about a low battery. Kept out of Services/BatteryAlert.qml so
// `node --test` can load it, as IdleInhibit.js is.
//
// Warnings come in steps: one at the threshold, then one more each time the
// charge falls another step, so 20%, 15%, 10%, 5% by default. A reading that
// jumps several steps at once (say, 22% before a suspend and 12% after) gives
// one warning for the lowest step reached, not a burst of three.
//
// Plugging in does not by itself start the steps over: a loose plug would then
// repeat the same warning each time it reconnects. The charge has to go up.

// The step a charge sits in, or -1 above the threshold: 20 for 16-20%, 15 for
// 11-15%, and so on.
function alertLevel(percent, threshold, step) {
    if (percent > threshold)
        return -1;
    return Math.max(0, threshold - step * Math.floor((threshold - percent) / step));
}

// The step to warn for now, or -1 for no warning. `last` is the lowest step
// already warned for, -1 when every step is armed.
function nextAlert(percent, last, threshold, step) {
    var level = alertLevel(percent, threshold, step);
    if (level < 0)
        return -1;
    if (last < 0 || level < last)
        return level;
    return -1;
}

// `last` after the charge has gone up to `percent`. Charging past the threshold
// arms every step again. Below it, a step is armed again once the charge is a
// full step above it, so 5% charged to 15% warns at 10% and 5% again, while the
// point or two a flickering charger adds changes nothing.
//
// On battery the threshold needs that full step too. The charge can only have
// gone up while the machine slept, or be a reading wobbling between 20 and 21.
function rearm(percent, charging, last, threshold, step) {
    if (last < 0 || percent > threshold + (charging ? 0 : step - 1))
        return -1;
    if (percent > threshold)
        return last;
    return Math.max(last, alertLevel(percent - step + 1, threshold, step));
}

// What one battery reading means: `level` is the step to warn for now, or -1,
// and `last` is what to pass in with the next reading.
//
// Zero counts as no reading. It is what UPower's properties hold before they
// are filled in, and a battery that is really at 0% was warned about at 5%.
function update(percent, charging, discharging, last, threshold, step) {
    if (!(percent > 0))
        return { level: -1, last: last };
    var armed = rearm(percent, charging, last, threshold, step);
    var level = discharging ? nextAlert(percent, armed, threshold, step) : -1;
    return { level: level, last: level < 0 ? armed : level };
}
