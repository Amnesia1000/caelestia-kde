.pragma library

// The English labels the default session entries ship with, as the config stores
// them. Saving the config writes these strings to shell.json, so a label equal to
// one of them is the default rather than a choice of the user, and the menu shows
// the translated label for it instead.

var builtinLabels = {
    "logout": "Log out",
    "shutdown": "Shut down",
    "sleep": "Sleep",
    "hibernate": "Hibernate",
    "reboot": "Restart",
    "lock": "Lock",
    "changeUser": "Switch user"
};

function resolve(entry, defaultLabels) {
    if (!entry)
        return "";
    var label = entry.label || "";
    var id = entry.id || "";
    if (label.length > 0 && label !== builtinLabels[id])
        return label;
    return defaultLabels[id] || label;
}
