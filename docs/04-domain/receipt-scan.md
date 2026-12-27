# Receipt scan and pre-fill

> Requirements: RF-FIN-77…83 · Gherkin: FAT-01…10 · Vectors: `finance-receipt.json` · Decision: [ADR-0012](https://github.com/castros-labs/castros-hub/blob/main/docs/adr/0012-on-device-receipt-reading.md).

The owner scans the receipt while recording an expense. The app reads it **on the phone**, fills in the amount, date and entity, and the owner confirms with **Guardar**. The PDF goes to the owner's Drive through the upload queue.

> **Status:** reading, pre-fill and keeping the PDF in Google Drive exist in the Android app. The Hub attaches, opens and removes a receipt, without reading it. Still to come: the warranty with the same file (R4).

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
| `D` | Document type | `FT`, `FS`, `FR`, `ND` → expense; `NC` → income in **Devoluções**; anything else → `unsupportedDocType` |
| `E` | Status | `A` (cancelled) → `cancelledDocument` |
| `F` | Date `YYYYMMDD` | Transaction date. Future → `futureDate`; older than 400 days → warning `oldDocument` |
| `H` | ATCUD | Kept on the receipt reference |
| `O` | Gross total with taxes | Amount in cents, parsed from the string (never through a float) |

A string that does not start with `A:…*B:` is `notFiscalQr` (shop URLs, loyalty codes). Missing or malformed `F` or `O` is `incompleteQr`. Every error falls back to text reading and shows the reason in one line.

The QR is looked for on **every page** before any text is read. With a usable QR, the text of the first page is only read when no entity has the NIF, to propose the printed name.

## 2. Text reading (fallback)

Text recognition runs on the phone. It returns columns apart ("TOTAL" in one place, "12,40" in another), so pieces side by side on the paper are first joined into one line (`receiptRows`). Lines are then normalised (`normalizeText`) before the rules below.

| Field | Rule |
|---|---|
| Amount | Amounts look like `12,40`, `12.40` or `1.234,56`. Candidate lines contain `TOTAL` or `A PAGAR` and none of `IVA`, `SUBTOTAL`, `BASE`, `DESCONTO`, `ILIQUIDO`, `IMPOSTO`, `ARTIGOS`, `QTD`. When a candidate line has no amount, the next line is used if it holds only an amount. The **largest** candidate wins. A total written with a space between thousands (`1 234,56`) looks like two numbers, so the amount stays empty |
| Date | First valid date in reading order (`dd/mm/yyyy`, `dd-mm-yyyy`, `dd.mm.yyyy`, `yyyy-mm-dd`) that is not after today and at most 400 days old |
| Issuer NIF | First NIF with a valid check digit on a line with `NIF`, `N.I.F`, `CONTRIBUINTE` or `NIPC` before the first line with `CLIENTE`, `ADQUIRENTE` or `CONSUMIDOR`, because the customer's NIF can be on a line of its own. Never `999999990` |
| Entity name | First line at the top of the first page with at least 3 letters that is not a title or a tax number (`FATURA`, `RECIBO`, `TALÃO`, `ORIGINAL`, `DUPLICADO`, `NIF`…), used only when the NIF matches no entity. At most 80 characters in the field |

**When in doubt, the field stays empty** and receives the focus. The date is the exception: it stays on today, with the notice "Data não lida: confirme-a." A wrong pre-filled value costs more than typing it.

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
- On **Guardar**, the NIF is added to the chosen entity (`arrayUnion`) in the same batch as the transaction, and the printed name becomes its `legalName` if it has none.
- An entity chosen before scanning is kept. If the NIF belongs to another one, the app says so ("O NIF da fatura é de «Loja A».") and the NIF does not move.
- Merging entities (RF-FIN-87) unions their NIFs. A NIF belongs to one entity at a time: the ficha in the Hub moves it or merges the two (RF-FIN-85).
- The category then comes from the categorisation engine as usual. A credit note (`NC`) goes to **Devoluções** (`refunds`), a choice that teaches no rule.

## 4. Confirmation and conflicts

- Read fields carry a small "da fatura" marker. Editing a field removes the marker.
- If the owner typed an amount before scanning and it differs from the one read, the app asks: "Usar 12,40 € da fatura ou manter 12,00 €?".
- Nothing is saved without **Guardar**. With a full QR and a known entity the flow is: Digitalizar → Guardar.

## 5. Storage in Drive

| Item | Rule |
|---|---|
| File | Scanned pages are joined into one PDF. A chosen image is compressed and wrapped in a PDF. A chosen PDF is kept as is, up to 5 MB: a bigger one still fills in the fields, but is not kept |
| Pages | Upright, without EXIF (no GPS), at most 800 KB each. The **width** decides the size, not the longest side: the shortest side goes down to 1240 px, so a long till receipt stays readable. JPEG quality from 80 to 50, then smaller |
| Folder | `castro's labs/Finance/Receipts/{year}/{month}/` from the transaction date, created on demand (`system/settings.driveFolders`). The development project uses `castro's labs (dev)` |
| Name | `{yyyy-mm-dd}_{entity, or description}_{amount}.pdf`, e.g. `2026-12-15_Loja A_12,40.pdf`. Changing the date, the entity or the amount later neither renames nor moves it |
| Until it is saved | The PDF waits in the cache of the app. "Não guardar a fatura" drops it and keeps the fields that were read; so does leaving without saving |
| Reference | `transactions/{id}.receipt` (`DriveFileRef` + `atcud`, `docType`, `source: scan \| file`) and `receiptPending` until the upload ends. A new transaction is written already with `receiptPending`: two writes could reach the server in another order |
| Upload | In the background, with the app open or closed ([seq-drive-upload](https://github.com/castros-labs/castros-hub/blob/main/docs/04-flows/seq-drive-upload.md)). Google asks for permission with the first receipt; after a "no", Atenção shows "Autorizar o Google Drive". What fails 5 times, or is refused, shows in Atenção and in "Faturas por enviar", with "Repetir" and "Descartar" |
| Attach | "Anexar fatura" on a transaction that exists, also on a pending one, but not on a transfer. Only the QR is looked for: no field changes, and a different total is only a notice |
| In the Hub | From the detail of a transaction, by dropping a file or choosing it: one PDF up to 5 MB, or up to 5 photographs joined in one PDF with the rules above. Same folder, same name. No queue: it is sent at once and only with a connection, and the reference is written after the file is in the Drive. A transaction that got a receipt, or started to wait for one, on another device meanwhile refuses it, and the file goes to the trash if nothing else uses it |
| Warranty | "Tem garantia" creates the warranty with `invoice` = the same `DriveFileRef`: one file, no second upload |
| Delete | Deleting the transaction keeps the file. "Remover fatura" asks first, clears the reference and moves the file to the **trash of the Drive**, where Google deletes it after 30 days. If another transaction uses the same file, it stays |
| Other phones | A receipt waits on the phone where it was scanned. On another one, or in the Hub, the transaction shows that it is pending and can stop waiting for it: the phone then throws its file away. Signing out loses what was not sent, after a warning |
| Dedupe | sha256 within the folder (RF-HUB-14): scanning the same PDF twice reuses the file |

## 6. Privacy

- Image processing, QR decoding and text recognition run **on the phone**, offline. No cloud OCR, no LLM, no third-party service ([ADR-0012](https://github.com/castros-labs/castros-hub/blob/main/docs/adr/0012-on-device-receipt-reading.md)).
- ML Kit sends Google **performance and utilisation metrics** of the libraries ([terms](https://developers.google.com/ml-kit/terms)), never the image, the QR or the text. Accepted by the owner in December 2026.
- The QR and text models are inside the app and need no connection. The scanner belongs to Google Play services, which **downloads it the first time it is used**; Google's "no connection" screen cannot be left with the back button, so the app first asks Android whether the scanner is installed. If it is not and there is no connection, the app explains and suggests "Escolher ficheiro".
- Temporary images (scanner, chosen file, pages of a PDF) are deleted when the reading ends, and when the app opens if Android closed it halfway.
- The recognised text lives only in memory while the form is open. It is never stored in Firestore, Drift, logs or Crashlytics. The lint rule of RF-FIN-75 covers the reader's output.
- Of the receipt, only the PDF leaves the phone, to the owner's own Drive. While it waits it is in the private `no_backup` folder of the app, and Android backups of the app are off.
- The scanner screen belongs to Google Play services and is not covered by the app's `FLAG_SECURE`. It shows only the paper the owner is pointing at, an accepted trade-off.

## 7. Libraries

| Step | Library (free, on-device) |
|---|---|
| Scanner | ML Kit Document Scanner (`google_mlkit_document_scanner`) |
| QR | ML Kit Barcode Scanning (`google_mlkit_barcode_scanning`) on each page |
| Text | ML Kit Text Recognition, Latin script (`google_mlkit_text_recognition`) |
| Chosen file | `file_selector`; pages of a PDF become images with Android's `PdfRenderer` (`ReceiptChannel.kt`) |
| Small pages | Android's `Bitmap` and `ExifInterface`, in `castros_core` |
| PDF for Drive | `pdfOfPhotos` of `castros_core`, shared with castros-tech, without a library: the images go in as they are, and the same pages always give the same file, which the dedupe needs |
| Queue and Drive | `castros_core`: `drift`, `workmanager`, `http` |

The models make the app bigger. In December 2026 the arm64 release went from 22 MB to 66 MB, of which about 27 MB are copies of ML Kit for other processors: `flutter build apk --split-per-abi` leaves them out (40 MB for arm64). The release build needs `android/app/proguard-rules.pro`, because the plugin mentions scripts that the app does not include.

The app asks for the pages through `ReceiptReader` (`lib/application/receipts/`), and only `lib/data/receipts/` knows ML Kit. The parsers (`FiscalQrParser`, `ReceiptTextReader`, `NifValidator`) live in `lib/domain/receipts/` as pure Dart, so they run against the shared vectors in the final test.
