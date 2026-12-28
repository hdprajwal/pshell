import QtQuick
import QtTest
import "../Components"

Item {
    id: scene

    width: 100
    height: 75

    readonly property var none: ({ url: "", width: -1, height: -1 })

    function pic(name) {
        return { url: Qt.resolvedUrl(name + ".png").toString(), width: 100, height: 75 };
    }

    Component {
        id: fadeComponent

        WallpaperFade {
            // The picture on top after each flip.
            property var shown: []

            anchors.fill: parent
            onFrontChanged: shown.push(front.picture.url.replace(/.*\/|\.png$/g, ""))
        }
    }

    Component {
        id: imageComponent

        WallpaperImage {}
    }

    TestCase {
        name: "WallpaperFade"
        when: windowShown

        // A fade with `name` on screen and nothing going on.
        function showing(name) {
            const fade = createTemporaryObject(fadeComponent, scene, { wanted: scene.pic(name) });
            settled(fade, name);
            fade.shown = [];
            return fade;
        }

        function settled(fade, name) {
            const url = name === "" ? "" : scene.pic(name).url;
            tryVerify(() => fade.front.picture.url === url && !fade.fading && fade.back.picture.url === "", 3000, "never settled on " + name);
            compare(String(fade.back.source), "");
            compare(fade.back.status, Image.Null);
        }

        function test_one_change_fades_once_and_lets_go() {
            const fade = showing("a");
            fade.wanted = scene.pic("b");
            tryVerify(() => fade.fading);
            // Both are up during the fade.
            compare(fade.back.picture.url, scene.pic("a").url);
            settled(fade, "b");
            compare(fade.shown, ["b"]);
            compare(fade.front.status, Image.Ready);
        }

        function test_same_picture_again() {
            const fade = showing("a");
            fade.wanted = scene.pic("a");
            wait(100);
            settled(fade, "a");
            compare(fade.shown, []);
        }

        // e and f are used nowhere else: Qt keeps small pictures around for a
        // while, and one it still has is ready at once.
        function test_back_to_the_first_during_a_load() {
            const fade = showing("a");
            fade.wanted = scene.pic("e");
            fade.wanted = scene.pic("a");
            wait(200);
            settled(fade, "a");
            compare(fade.shown, []);
        }

        function test_last_of_several_during_a_load() {
            const fade = showing("a");
            fade.wanted = scene.pic("f");
            fade.wanted = null;
            // f is ready while the size of c is still being read.
            wait(200);
            compare(fade.shown, []);
            fade.wanted = scene.pic("c");
            settled(fade, "c");
            compare(fade.shown, ["c"]);
        }

        function test_last_of_several_during_a_fade() {
            const fade = showing("a");
            fade.wanted = scene.pic("b");
            tryVerify(() => fade.fading);
            fade.wanted = scene.pic("c");
            fade.wanted = scene.pic("d");
            // The slot fading out keeps its picture until it is gone.
            compare(fade.back.picture.url, scene.pic("a").url);
            settled(fade, "d");
            compare(fade.shown, ["b", "d"]);
        }

        function test_unset_and_broken() {
            const fade = showing("a");
            fade.wanted = scene.none;
            settled(fade, "");
            fade.wanted = scene.pic("b");
            settled(fade, "b");
            fade.wanted = scene.pic("missing");
            settled(fade, "missing");
            compare(fade.front.status, Image.Error);
            fade.wanted = scene.pic("c");
            settled(fade, "c");
        }

        function test_image_take() {
            const image = createTemporaryObject(imageComponent, scene);
            compare(image.status, Image.Null);
            image.take(scene.pic("a"));
            tryCompare(image, "status", Image.Ready);
            compare(image.implicitWidth, 100);
            compare(image.implicitHeight, 75);
            // Again, as a new object with the same contents: no reload.
            image.take(scene.pic("a"));
            compare(image.status, Image.Ready);
            image.take(scene.none);
            compare(image.status, Image.Null);
        }
    }
}
