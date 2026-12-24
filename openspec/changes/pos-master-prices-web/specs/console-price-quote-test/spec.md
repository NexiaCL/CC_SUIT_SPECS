## ADDED Requirements

### Requirement: A price can be quoted without side effects
The Test a price tab SHALL send `POST /v1/price-quotes/test` with the store, the presentation, the quantity as a string and optionally the terminal, the customer segment, the instant and the store tax category, and SHALL show the candidate lists, the chosen list, entry and tier, the override applied, the tax category, rate and mode, the base and unit price, the line amount and the exact and rounded figures, all as the API returned them.

#### Scenario: A priced presentation
- **WHEN** the user quotes a presentation with a published price for a store
- **THEN** the unit price and the line amount are shown with the list and the entry that gave them

#### Scenario: An override wins
- **WHEN** an override is in force
- **THEN** the override is shown with its type and value next to the base price

#### Scenario: No price
- **WHEN** the API answers 422 because no price applies
- **THEN** the tab explains it in the language of the console

#### Scenario: Nothing is written
- **WHEN** the quote runs
- **THEN** the tab says that nothing is saved or published

### Requirement: A presentation is chosen with a picker
The console SHALL offer a picker that searches products (`GET /v1/products?q=`), lets the user choose one and then one of its presentations, and SHALL return the presentation id to the form that asked for it. The picker SHALL show code and name, never an id.

#### Scenario: Search and choose
- **WHEN** the user types part of a product name and chooses a presentation
- **THEN** the form holds that presentation and shows its code and name

#### Scenario: No match
- **WHEN** the search finds nothing
- **THEN** the picker says so and keeps the form unchanged
