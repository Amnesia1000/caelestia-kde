import QtQuick
import "../../../shell/modules/launcher/services/mergeResults.js" as MergeResults

QtObject {
    Component.onCompleted: {
        let failures = 0;
        function expect(name, actual, wanted) {
            if (JSON.stringify(actual) !== JSON.stringify(wanted)) {
                console.error(name + ": got " + JSON.stringify(actual) + ", expected " + JSON.stringify(wanted));
                failures++;
            }
        }

        const apps = [
            { name: "Firefox" },
            { name: "Zen Browser" }
        ];
        const matches = [
            { text: "Firefox", runner: "krunner_services" },
            { text: "Files", runner: "krunner_places" },
            { text: " zen browser ", runner: "krunner_services" },
            { text: "", runner: "krunner_services" }
        ];

        const merged = MergeResults.mergeResults(apps, matches);
        expect("apps stay first", merged.slice(0, 2), apps);
        expect("duplicates are dropped", merged.map(r => r.text ?? r.name), ["Firefox", "Zen Browser", "Files"]);
        expect("no matches leaves the apps alone", MergeResults.mergeResults(apps, []), apps);
        expect("no apps returns the matches", MergeResults.mergeResults([], [{ text: "Files" }]).length, 1);
        expect("null inputs are safe", MergeResults.mergeResults(null, null), []);

        if (failures > 0)
            console.error(failures + " failure(s)");
        else
            console.log("all KRunner merge checks passed");

        Qt.exit(failures > 0 ? 1 : 0);
    }
}
