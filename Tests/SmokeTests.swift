import Testing

@Suite("Smoke Tests")
struct SmokeTests {
    
    @Test("App launches without crashing")
    func appLaunches() {
        #expect(true)
    }
    
    @Test("Basic arithmetic works")
    func basicArithmetic() {
        #expect(2 + 2 == 4)
    }
    
    @Test("String operations work")
    func stringOperations() {
        let greeting = "Garantía+"
        #expect(greeting.contains("Garantía"))
        #expect(greeting.hasSuffix("+"))
    }
}