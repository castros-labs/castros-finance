# Receipt scan and pre-fill

> Requirements: RF-FIN-77…83 · Gherkin: FAT-01…08 · Vectors: `finance-receipt.json` · Decision: [ADR-0012](https://github.com/castros-labs/castros-hub/blob/main/docs/adr/0012-on-device-receipt-reading.md).

The owner scans the receipt while recording an expense. The app reads it **on the phone**, fills in the amount, date and entity, and the owner confirms with **Guardar**. The PDF goes to the owner's Drive through the upload queue.

## Flow

```mermaid
flowchart TD
  A["Registo rápido: Digitalizar fatura"] --> B["Document scanner on the phone<br/>edges, crop, perspective, ≤ 5 pages"]
  A2["Escolher ficheiro (PDF or image)"] --> C
  B --> C{"AT fiscal QR found?"}
  C -- yes --> D["FiscalQrParser"]
  D -- ok --> F["Fill amount, date, NIF, type<br/>(marked 'da fatura')"]
  D -- "error: cancelled, unsupported,<br/>incomplete, future" --> E
  C -- no --> E["Text recognition on the phone<br/>ReceiptTextReader"]
  E --> F
  F --> G{"Issuer NIF matches an entity?"}
  G -- yes --> H["Entity chosen + category from the engine"]
  G -- no --> I["Match by name read at the top,<br/>else propose a new entity"]
  H --> J["Owner reviews and taps Guardar"]
  I --> J
  J --> K["Ledger batch (offline) + receipt queued<br/>'Fatura pendente'"]
  K --> L["Upload queue → Drive<br/>Finance/Receipts/{year}/{month}/"]
```

## 1. Fiscal QR (preferred)

Portuguese invoices from certified software carry a QR code defined by Portaria 195/2020. Its message is a list of `code:value` fields joined by `*`. Monetary values use `.` with two decimals.

| Field | Meaning | Use in the app |
|---|---|---|
| `A` | Issuer NIF | Entity match (RF-FIN-80). An invalid NIF is dropped with a warning; amount and date are kept |
| `B` | Customer NIF (`999999990` = final consumer) | Ignored |
| `D` | Document type | `FT`, `FS`, `FR`, `ND` → expense; `NC` → income in **Reembolsos**; anything else → `unsupportedDocType` |
| `E` | Status | `A` (cancelled) → `cancelledDocument` |
| `F` | Date `YYYYMMDD` | Transaction date. Future → `futureDate`; older than 400 days → warning `oldDocument` |
| `H` | ATCUD | Kept on the receipt reference |
| `O` | Gross total with taxes | Amount in cents, parsed from the string (never through a float) |

A string that does not start with `A:…*B:` is `notFiscalQr` (shop URLs, loyalty codes). Missing or malformed `F` or `O` is `incompleteQr`. Every error falls back to text reading and shows the reason in one line.

## 2. Text reading (fallback)

Text recognition runs on the phone. Lines are normalised (upper case, no accents, single spaces) before the rules below.

| Field | Rule |
|---|---|
| Amount | Amounts look like `12,40`, `12.40` or `1.234,56`. Candidate lines contain `TOTAL` or `A PAGAR` and none of `IVA`, `SUBTOTAL`, `BASE`, `DESCONTO`, `ILIQUIDO`, `IMPOSTO`, `ARTIGOS`, `QTD`. When a candidate line has no amount, the next line is used. The **largest** candidate wins |
| Date | First valid date in reading order (`dd/mm/yyyy`, `dd-mm-yyyy`, `dd.mm.yyyy`, `yyyy-mm-dd`) that is not after today and at most 400 days old |
| Issuer NIF | First NIF with a valid check digit on a line with `NIF`, `N.I.F`, `CONTRIBUINTE` or `NIPC` and without `CLIENTE`, `ADQUIRENTE` or `CONSUMIDOR`. Never `999999990` |
| Entity name | First non-empty line at the top of the first page, used only when the NIF matches no entity |

**When in doubt, the field stays empty** and receives the focus. A wrong pre-filled value costs more than typing it.

### NIF check digit

A NIF has 9 digits, starts with an allowed prefix (`1`, `2`, `3`, `5`, `6`, `8`, or `45`, `70`, `71`, `72`, `74`, `75`, `77`, `79`, `90`, `91`, `98`, `99`) and satisfies:

```
s = Σ d[i] × (9 − i), i = 0…7
check = 0 if s mod 11 < 2 else 11 − (s mod 11)
valid ⇔ d[8] = check
```

## 3. Entity by NIF

The issuer NIF is **always collected** and is the entity's identity, so one company never ends up under two names ([Entities](transactions-and-third-parties.md#entities-merchants)).

- `entities/{id}.nifs` holds the issuer NIFs seen for that entity. A shop with several NIFs (franchises) can hold more than one.
- NIF known → entity chosen silently and shown with the **name from the ficha**, never the name printed on the receipt. Unknown → match by `normalizedName` of the name read; no match → "Nova entidade: «nome lido»?" with the name editable, and the printed name kept as `legalName`.
- On **Guardar**, the NIF is added to the chosen entity (`arrayUnion`) in the same batch as the transaction.
- Merging entities (RF-FIN-87) unions their NIFs. A NIF belongs to one entity at a time: the ficha in the Hub moves it or merges the two (RF-FIN-85).
- The category then comes from the categorisation engine as usual. A credit note (`NC`) goes to **Reembolsos**.

## 4. Confirmation and conflicts

- Read fields carry a small "da fatura" marker. Editing a field removes the marker.
- If the owner typed an amount before scanning and it differs from the one read, the app asks: "Usar 12,40 € da fatura ou manter 12,00 €?".
- Nothing is saved without **Guardar**. With a full QR and a known entity the flow is: Digitalizar → Guardar.

## 5. Storage in Drive

| Item | Rule |
|---|---|
| File | Scanned pages are joined into one PDF. A chosen PDF is kept as is; a chosen image is compressed (RF-HUB-15) and wrapped in a PDF |
| Folder | `Castro's Labs/Finance/Receipts/{year}/{month}/` from the transaction date, created on demand (`system/settings.driveFolders.receiptsByMonth`) |
| Name | `{yyyy-mm-dd}_{entity}_{amount}.pdf`, e.g. `2026-12-15_Loja A_12,40.pdf` |
| Reference | `transactions/{id}.receipt` (`DriveFileRef` + `atcud`, `docType`, `source: scan \| file`) and `receiptPending` until the upload ends |
| Warranty | "Tem garantia" creates the warranty with `invoice` = the same `DriveFileRef`: one file, no second upload |
| Delete | Deleting the transaction keeps the file. "Remover fatura" deletes it from Drive (allowed by `drive.file`) and clears the reference |
| Dedupe | sha256 within the folder (RF-HUB-14): scanning the same PDF twice reuses the file |

## 6. Privacy

- Image processing, QR decoding and text recognition run **on the phone**, offline. No cloud OCR, no LLM, no third-party service ([ADR-0012](https://github.com/castros-labs/castros-hub/blob/main/docs/adr/0012-on-device-receipt-reading.md)).
- The recognised text lives only in memory while the quick add sheet is open. It is never stored in Firestore, Drift, logs or Crashlytics. The lint rule of RF-FIN-75 covers the reader's output.
- Only the PDF leaves the phone, to the owner's own Drive.
- The scanner screen belongs to Google Play services and is not covered by the app's `FLAG_SECURE`. It shows only the paper the owner is pointing at, an accepted trade-off.

## 7. Libraries

| Step | Library (free, on-device) |
|---|---|
| Scanner | ML Kit Document Scanner (`google_mlkit_document_scanner`) |
| QR | ML Kit Barcode Scanning (`google_mlkit_barcode_scanning`) on each page |
| Text | ML Kit Text Recognition, Latin script (`google_mlkit_text_recognition`) |
| PDF | `pdf` package |

The parsers (`FiscalQrParser`, `ReceiptTextReader`, `NifValidator`) live in `lib/domain/receipts/` as pure Dart, so they run against the shared vectors in the final test.
