extension AsyncStream {
    /// Recolecta los primeros `count` valores. Si el stream nunca llega a emitirlos, la prueba
    /// falla por el `.timeLimit` de la suite.
    func collect(first count: Int) async -> [Element] {
        var values: [Element] = []
        for await value in prefix(count) {
            values.append(value)
        }
        return values
    }
}
