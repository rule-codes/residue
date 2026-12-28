# residue

Arithmetic modulo a number, at a fixed width, whose steps do not depend on the values.

Class: atom.

Licence: AGPL 3.0 only, or the [commercial licence](https://rule.codes/licence), from €1,000 a year.

## Install

- `.package(url: "https://github.com/rule-codes/residue", branch: "main")`
- `.product(name: "Residue", package: "residue")`

Module `Tagged` here has the same name as the one of pointfreeco/swift-tagged; to use both, write:

`.product(name: "Tagged", package: "swift-tagged", moduleAliases: ["Tagged": "PointFreeTagged"])`

## Products

- `Residue` (library)

## Platforms

- macOS 27
- iOS 27
- tvOS 27
- watchOS 27
- visionOS 27

## Interface

### Residue

- `Residue` (struct)
- `Residue.Condition` (struct)
- `Residue.Error` (enum)
- `Residue.Modulus` (struct)
- `Residue.Modulus.Error` (enum)
