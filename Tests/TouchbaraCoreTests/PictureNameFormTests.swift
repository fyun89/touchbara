import Testing

@testable import TouchbaraCore

/// The file name a button picture is saved under, and the rule that says which names in `images/` are the ones
/// Touchbara writes for an item. The sweep moves a file to the Trash only when its name
/// passes this rule for the item that named it, so a hand-named file is never one of them.
@Suite("Picture names made for an item")
struct PictureNameFormTests {
    /// Input: the item id "button-deploy" and the content hash "1a2b3c4d". Expected: the name
    /// "button-deploy-1a2b3c4d.png". Why: the name carries the item it belongs to and the content it holds, so a
    /// new picture gives a new name and the sweep can tell whose file each name is.
    @Test("a picture is named for its item, then eight hex digits of its content, then .png")
    func nameHoldsTheItemAndTheContentHash() {
        let name = PictureFileName.name(forItem: "button-deploy", hash: "1a2b3c4d")
        #expect(name == "button-deploy-1a2b3c4d.png")
    }

    /// Input: the name "button-deploy-1a2b3c4d.png" for its own item, as a control, then the same name for another
    /// item, and names a person or a bad copy could give: "holiday.png", a seven digit hash, a nine digit hash,
    /// upper case hex, another extension, a name that leaves the folder, a trailing slash and a letter that is not
    /// hex. Expected: the control is the item's Touchbara name, and every other name is refused for
    /// "button-deploy". Why: the sweep removes only the names Touchbara writes for the item that named them, so any
    /// other name is never removed.
    @Test("only the name made for the item is its Touchbara name")
    func onlyTheItemsOwnNameIsItsTouchbaraName() {
        let own = "button-deploy-1a2b3c4d.png"
        #expect(
            PictureFileName.isTouchbaraName(own, forItem: "button-deploy"), "the control must be accepted")
        let refused = [
            "holiday.png", "button-other-1a2b3c4d.png", "button-deploy-1a2b3c4.png",
            "button-deploy-1a2b3c4d5.png", "button-deploy-1A2B3C4D.png", "button-deploy-1a2b3c4d.jpg",
            "../button-deploy-1a2b3c4d.png", "button-deploy-1a2b3c4d.png/", "button-deploy-1a2b3c4dz.png"
        ]
        for name in refused {
            let refusal = PictureFileName.isTouchbaraName(name, forItem: "button-deploy") == false
            #expect(refusal, "'\(name)' must not be the Touchbara name of button-deploy")
        }
    }

    /// Input: the name "button-a-1a2b3c4d-1a2b3c4d.png" for the item "button-a-1a2b3c4d", and the same name for
    /// the item "button-a". Expected: the first is the item's Touchbara name, and the second is not. Why: an id
    /// that ends like a hash is still matched by its own name, and a name made for a longer id is never taken
    /// for a shorter one's.
    @Test("an id that ends like a hash is matched by its own name only")
    func idEndingLikeAHashIsMatchedByItsOwnName() {
        let name = "button-a-1a2b3c4d-1a2b3c4d.png"
        #expect(PictureFileName.isTouchbaraName(name, forItem: "button-a-1a2b3c4d"))
        #expect(PictureFileName.isTouchbaraName(name, forItem: "button-a") == false)
    }
}
