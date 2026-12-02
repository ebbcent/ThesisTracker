import Foundation

// MARK: - 5.40 Mode mots : conversion à la saisie
// Les totaux sont toujours stockés en signes. En mode mots, les champs de saisie
// affichent et reçoivent des mots (1 mot = 5 signes, comme `formatCount`).

extension DataStore {
    /// Nombre tapé dans un champ de saisie → signes stockés.
    func charsFromInput(_ value: Int) -> Int {
        data.useWordCount ? value * 5 : value
    }

    /// Signes stockés → nombre à montrer dans un champ de saisie.
    func inputFromChars(_ chars: Int) -> Int {
        data.useWordCount ? chars / 5 : chars
    }
}
