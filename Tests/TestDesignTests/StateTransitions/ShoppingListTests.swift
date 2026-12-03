import TestDesign
import Testing

struct ShoppingListTests {
    @Test
    func checkingOffMilkAndUndoingRestoresTheShoppingList() throws {
        var stillToBuy: Set<String> = ["Milk", "Bread"]

        try verifyTransitions {
            Event { stillToBuy.remove("Milk") } expect: {
                try #require(stillToBuy == ["Bread"])
            }
            Event { stillToBuy.insert("Milk") } expect: {
                #expect(stillToBuy == ["Milk", "Bread"])
            }
        }
    }
}
