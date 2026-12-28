import QtQuick
import QtTest
import qs.Ui

Item {
    id: scene
    width: 100
    height: 100

    property int builds: 0
    property int escapes: 0

    KeyboardPanel {
        id: lazy
        anchorItem: null
        bar: null
        focusTarget: lazy.loadedContent
        contentHeight: lazy.fittedContentHeight(lazy.loadedContentHeight)

        content: PanelKeyCatcher {
            implicitHeight: 42
            onCloseRequested: lazy.close()
            Component.onCompleted: scene.builds++
        }
    }

    // What a widget from before `content` looks like: children declared
    // directly, an id the rest of the file reaches, and no focusTarget.
    KeyboardPanel {
        id: direct
        anchorItem: null
        bar: null
        contentHeight: direct.fittedContentHeight(child.implicitHeight)

        Item {
            id: child
            anchors.fill: parent
            implicitHeight: 30
            focus: true
            Keys.onEscapePressed: {
                scene.escapes++;
                direct.close();
            }
        }
    }

    KeyboardPanel {
        id: early
        anchorItem: null
        bar: null
        content: Item {
            property int mark: 7
        }
    }

    TestCase {
        name: "KeyboardPanel"
        when: windowShown

        function test_lazy_content() {
            compare(lazy.loadedContent, null);
            compare(scene.builds, 0);
            compare(lazy.loadedContentHeight, 0);

            lazy.open = true;
            const first = lazy.loadedContent;
            verify(first !== null, "opening builds the content");
            compare(lazy.focusTarget, first);
            compare(lazy.contentHeight, 42 + lazy.verticalContentInset, "the first open has the content's height");
            tryVerify(() => first.activeFocus, 2000, "the content has focus on the first open");

            keyClick(Qt.Key_Escape);
            compare(lazy.open, false);
            compare(lazy.loadedContent, first, "closing keeps the content");

            lazy.open = true;
            compare(lazy.loadedContent, first);
            compare(scene.builds, 1, "reopening does not build it again");
            tryVerify(() => first.activeFocus, 2000, "and it has focus again");
            lazy.open = false;
            tryCompare(lazy, "visible", false);
        }

        function test_direct_children() {
            verify(child.parent !== null, "direct children are built at startup");
            compare(direct.loadedContent, null);
            compare(direct.ensureContent(), null);

            // The empty content Loader must not take the focus this child
            // asked for. There is no focusTarget here to give it back.
            direct.open = true;
            tryVerify(() => child.activeFocus, 2000, "a direct child keeps its own focus");
            keyClick(Qt.Key_Escape);
            compare(scene.escapes, 1);
            compare(direct.open, false);
            compare(direct.loadedContent, null);
            tryCompare(direct, "visible", false);
        }

        function test_ensure_content() {
            compare(early.loadedContent, null);
            compare(early.ensureContent().mark, 7);
            compare(early.open, false);
            compare(early.visible, false);
        }
    }
}
