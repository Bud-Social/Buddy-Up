"""Inventory import: parse a stock sheet, preview it, then apply it.

Three deliberate properties:

* **Preview is stored, confirm applies that exact batch.** What the operator
  reviewed cannot drift because the uploaded file changed afterwards.
* **Nothing touches stock until confirm.** The preview only reads.
* **Every applied row writes an ``InventoryAdjustment``.** The import is an
  audit trail, not a bulk UPDATE that bypasses the ledger of stock changes.

Supported formats today are CSV and XLSX (``openpyxl`` is already a backend
dependency). PDF is wired through the same parser registry but requires
``pdfplumber``; when it is not installed the upload is refused with a clear
message instead of a 500. OCR for scanned pages is a further layer on top of
that and is intentionally not pretended here.
"""

import csv
import io
import re
from dataclasses import dataclass, field

from django.db import transaction
from django.utils import timezone

from .models import (
    InventoryAdjustment, InventoryImportBatch, InventoryImportRow, Product,
)


MAX_FILE_BYTES = 5 * 1024 * 1024
MAX_ROWS = 5000

# Header aliases, lower-cased and stripped. Real stock sheets are messy.
BARCODE_HEADERS = {'barcode', 'bar code', 'ean', 'upc', 'gtin', 'barcode (ean/upc)'}
NAME_HEADERS = {'name', 'product', 'product name', 'title', 'item', 'item name'}
QUANTITY_HEADERS = {'quantity', 'qty', 'stock', 'stock quantity', 'count', 'units', 'on hand'}
MODE_HEADERS = {'mode', 'action', 'operation', 'adjustment', 'type'}

ABSOLUTE_MODES = {'absolute', 'set', 'stock', 'count', 'override'}
DELTA_MODES = {'delta', 'adjust', 'add', 'remove', 'increment', 'decrement'}


class InventoryImportError(ValueError):
    """A file-level problem (format, size, unreadable content)."""

    def __init__(self, message, *, code='invalid_import'):
        super().__init__(message)
        self.code = code


class InventoryImportConflict(RuntimeError):
    """The batch is no longer in a state that can be applied."""


@dataclass
class ParsedRow:
    line_number: int
    raw: dict
    barcode: str = ''
    name: str = ''
    quantity: int | None = None
    mode: str = ''
    parse_error: str = ''


@dataclass
class ParseResult:
    source_format: str
    rows: list = field(default_factory=list)


def _normalise_header(value):
    return str(value or '').strip().lower()


def _clean_cell(value):
    if value is None:
        return ''
    return str(value).strip()


def _to_int(value):
    """``10``, ``'10'`` and Excel's ``10.0`` all mean ten; anything else is None."""
    text = _clean_cell(value)
    if not text:
        return None
    try:
        number = float(text.replace(',', ''))
    except ValueError:
        return None
    if number != int(number):
        return None
    return int(number)


def _row_from_cells(line_number, cells, default_mode):
    cells = {k: v for k, v in cells.items() if k is not None}
    raw = {str(k): _clean_cell(v) for k, v in cells.items() if _clean_cell(v)}
    if not raw:
        return None
    lowered = {_normalise_header(k): v for k, v in cells.items()}

    def pick(headers):
        for key, value in lowered.items():
            if key in headers:
                return value
        return ''

    barcode = _clean_cell(pick(BARCODE_HEADERS))
    name = _clean_cell(pick(NAME_HEADERS))
    quantity = _to_int(pick(QUANTITY_HEADERS))
    raw_mode = _normalise_header(pick(MODE_HEADERS))
    mode = default_mode
    if raw_mode:
        if raw_mode in ABSOLUTE_MODES:
            mode = 'absolute'
        elif raw_mode in DELTA_MODES:
            mode = 'delta'

    error = ''
    if not barcode and not name:
        error = 'Provide a barcode or a product name.'
    elif quantity is None:
        error = 'Quantity must be a whole number.'
    elif mode == 'absolute' and quantity < 0:
        error = 'Stock cannot be set below zero.'

    return ParsedRow(
        line_number=line_number, raw=raw, barcode=barcode, name=name,
        quantity=quantity, mode=mode, parse_error=error,
    )


def _parse_csv(content, default_mode):
    try:
        text = content.decode('utf-8-sig')
    except UnicodeDecodeError:
        try:
            text = content.decode('latin-1')
        except UnicodeDecodeError as exc:  # pragma: no cover - latin-1 never fails
            raise InventoryImportError('The CSV file is not readable text.') from exc
    reader = csv.DictReader(io.StringIO(text))
    if not reader.fieldnames:
        raise InventoryImportError('The CSV file has no header row.')
    rows = []
    for index, cells in enumerate(reader, start=2):
        row = _row_from_cells(index, cells, default_mode)
        if row is not None:
            rows.append(row)
    return rows


def _parse_xlsx(content, default_mode):
    from openpyxl import load_workbook

    try:
        workbook = load_workbook(
            io.BytesIO(content), read_only=True, data_only=True,
        )
    except Exception as exc:
        raise InventoryImportError('The spreadsheet could not be read.') from exc
    sheet = workbook.active
    iterator = sheet.iter_rows(values_only=True)
    header = None
    rows = []
    for index, values in enumerate(iterator, start=1):
        if header is None:
            if not any(_clean_cell(v) for v in values):
                continue
            header = [_clean_cell(v) for v in values]
            continue
        cells = {header[i]: values[i] for i in range(min(len(header), len(values)))}
        row = _row_from_cells(index, cells, default_mode)
        if row is not None:
            rows.append(row)
    workbook.close()
    if header is None:
        raise InventoryImportError('The spreadsheet is empty.')
    return rows


KNOWN_HEADERS = (
    BARCODE_HEADERS | NAME_HEADERS | QUANTITY_HEADERS | MODE_HEADERS
)


def _group_words_into_lines(words, tolerance=4.0):
    """Cluster positioned words into visual lines by their top coordinate."""
    lines = []
    for word in sorted(words, key=lambda w: (w['top'], w['x0'])):
        if lines and abs(word['top'] - lines[-1][0]['top']) <= tolerance:
            lines[-1].append(word)
        else:
            lines.append([word])
    return [sorted(line, key=lambda w: w['x0']) for line in lines]


def _pdf_page_rows(page, default_mode, start_line):
    """Rebuild columns from word positions against the header row.

    PDF text has no cells, only coordinates. The header row defines the
    columns; every later word is assigned to the column whose header start it
    is nearest to (by midpoint boundaries).
    """
    lines = _group_words_into_lines(page.extract_words() or [])
    if not lines:
        return []
    header_words = lines[0]
    header = [word['text'] for word in header_words]
    if not any(_normalise_header(text) in KNOWN_HEADERS for text in header):
        raise InventoryImportError(
            'The first line of the PDF is not a recognizable header row.',
            code='unreadable_pdf',
        )
    starts = [word['x0'] for word in header_words]
    bounds = [
        (starts[i] + starts[i + 1]) / 2 for i in range(len(starts) - 1)
    ]

    rows = []
    for offset, line in enumerate(lines[1:], start=1):
        cells = {text: [] for text in header}
        for word in line:
            column = 0
            while column < len(bounds) and word['x0'] > bounds[column]:
                column += 1
            cells[header[column]].append(word['text'])
        parsed = _row_from_cells(
            start_line + offset,
            {key: ' '.join(value) for key, value in cells.items()},
            default_mode,
        )
        if parsed is not None:
            rows.append(parsed)
    return rows


def _rows_from_text(text, default_mode, start_line):
    """Parse OCR text: the first line with known headers defines the columns.

    OCR has no coordinates, so cells are split on runs of two or more spaces
    (or tabs) and mapped to the header by position.
    """
    lines = [line for line in (text or '').splitlines() if line.strip()]
    header = None
    rows = []
    for offset, raw in enumerate(lines):
        cells = [cell.strip() for cell in re.split(r'\s{2,}|\t', raw) if cell.strip()]
        if header is None:
            if any(_normalise_header(cell) in KNOWN_HEADERS for cell in cells):
                header = cells
            continue
        if len(cells) < 2:
            continue
        mapped = {
            header[index]: cells[index]
            for index in range(min(len(header), len(cells)))
        }
        parsed = _row_from_cells(start_line + offset, mapped, default_mode)
        if parsed is not None:
            rows.append(parsed)
    return rows


def _ocr_pdf(content, default_mode):
    """Read a scanned PDF by rendering pages and running tesseract.

    Only used when the text layer yielded nothing. pypdfium2 ships with
    pdfplumber, and the tesseract binary is installed in the backend image.
    """
    import pypdfium2
    import pytesseract

    document = pypdfium2.PdfDocument(content)
    rows = []
    try:
        for page_index in range(len(document)):
            page = document[page_index]
            image = page.render(scale=2.0).to_pil()
            rows.extend(_rows_from_text(
                pytesseract.image_to_string(image), default_mode, len(rows),
            ))
    finally:
        document.close()
    return rows


def _parse_pdf(content, default_mode):
    """Extract rows from a text-layer PDF.

    A scanned page has no text to extract; OCR is a separate dependency
    (tesseract) that this deployment does not install, so a scan gets a clear
    message to export the sheet as CSV instead.
    """
    try:
        import pdfplumber
    except ImportError as exc:
        raise InventoryImportError(
            'PDF import is not enabled on this deployment yet. Upload CSV or XLSX, '
            'or export the sheet as CSV.',
            code='format_not_supported',
        ) from exc

    try:
        pdf = pdfplumber.open(io.BytesIO(content))
    except Exception as exc:
        raise InventoryImportError(
            'That PDF could not be read.', code='unreadable_pdf',
        ) from exc

    rows = []
    with pdf:
        try:
            for page in pdf.pages:
                rows.extend(_pdf_page_rows(page, default_mode, len(rows)))
        except InventoryImportError:
            raise
        except Exception as exc:
            raise InventoryImportError(
                'That PDF could not be read.', code='unreadable_pdf',
            ) from exc
    if not rows:
        # No text layer: it is a scan. OCR is the last resort.
        try:
            rows = _ocr_pdf(content, default_mode)
        except ImportError as exc:
            raise InventoryImportError(
                'PDF OCR is not available on this deployment. Export the sheet '
                'as CSV instead.',
                code='format_not_supported',
            ) from exc
        except Exception as exc:  # noqa: BLE001 - OCR backend failure
            raise InventoryImportError(
                'That PDF has no text layer and OCR could not read it. Export '
                'the sheet as CSV instead.',
                code='unreadable_pdf',
            ) from exc
    if not rows:
        raise InventoryImportError(
            'No rows could be read from that PDF. If it is a scan, export the '
            'sheet as CSV instead.',
            code='unreadable_pdf',
        )
    return rows


PARSERS = {
    'csv': _parse_csv,
    'xlsx': _parse_xlsx,
    'pdf': _parse_pdf,
}

EXTENSIONS = {
    '.csv': 'csv',
    '.txt': 'csv',
    '.xlsx': 'xlsx',
    '.pdf': 'pdf',
}


def parse_upload(upload, default_mode):
    """``ParseResult`` for an uploaded file, or ``InventoryImportError``."""
    if upload is None:
        raise InventoryImportError('Choose a CSV, XLSX or PDF file to import.')
    if upload.size and upload.size > MAX_FILE_BYTES:
        raise InventoryImportError('The file is larger than 5 MB.')
    filename = str(getattr(upload, 'name', '') or '')
    extension = ''
    if '.' in filename:
        extension = '.' + filename.rsplit('.', 1)[1].lower()
    source_format = EXTENSIONS.get(extension)
    if source_format is None:
        raise InventoryImportError(
            'Unsupported file type. Upload CSV, XLSX or PDF.',
            code='format_not_supported',
        )
    content = upload.read()
    rows = PARSERS[source_format](content, default_mode)
    if len(rows) > MAX_ROWS:
        raise InventoryImportError(
            f'Too many rows ({len(rows)}). The limit is {MAX_ROWS} per import.',
        )
    if not rows:
        raise InventoryImportError('The file has no data rows.')
    return ParseResult(source_format=source_format, rows=rows)


def _match_product(shop, barcode, name):
    """``(product, error)``. Barcode is authoritative when present."""
    if barcode:
        matches = list(Product.objects.filter(shop=shop, barcode__iexact=barcode)[:2])
        if len(matches) == 1:
            return matches[0], ''
        if len(matches) > 1:
            return None, 'More than one product has this barcode.'
        return None, f'No product in this shop has barcode "{barcode}".'
    matches = list(Product.objects.filter(shop=shop, name__iexact=name)[:2])
    if len(matches) == 1:
        return matches[0], ''
    if len(matches) > 1:
        return None, f'More than one product is named "{name}". Use a barcode.'
    return None, f'No product in this shop is named "{name}".'


@transaction.atomic
def create_preview(shop, actor, upload, default_mode='absolute'):
    """Parse the upload and persist a reviewable preview. Touches no stock."""
    parsed = parse_upload(upload, default_mode)
    batch = InventoryImportBatch.objects.create(
        shop=shop, actor=actor,
        source_filename=str(getattr(upload, 'name', '') or '')[:255],
        source_format=parsed.source_format,
        default_mode=default_mode,
    )

    # Sequential running totals: two rows for the same product must preview as
    # "after row 1, then after row 2", exactly as they will apply.
    running = {}
    matched = errors = 0
    for parsed_row in parsed.rows:
        product = None
        error = parsed_row.parse_error
        if not error:
            product, error = _match_product(
                shop, parsed_row.barcode, parsed_row.name,
            )
        previous = resulting = None
        if product is not None:
            previous = running.get(product.pk, product.stock_quantity)
            if error:
                pass
            elif parsed_row.mode == 'delta':
                candidate = previous + (parsed_row.quantity or 0)
                if candidate < 0:
                    error = 'This adjustment would make stock negative.'
                else:
                    resulting = candidate
            else:
                resulting = parsed_row.quantity
            if resulting is not None:
                running[product.pk] = resulting
                matched += 1
        if error:
            errors += 1
        InventoryImportRow.objects.create(
            batch=batch, line_number=parsed_row.line_number, raw=parsed_row.raw,
            barcode=parsed_row.barcode[:64], name=parsed_row.name[:200],
            mode=parsed_row.mode or default_mode, quantity=parsed_row.quantity,
            matched_product=product, previous_quantity=previous,
            resulting_quantity=resulting, error=error[:300],
        )

    batch.summary = {
        'rows': len(parsed.rows), 'matched': matched, 'errors': errors,
        'source_format': parsed.source_format,
    }
    batch.save(update_fields=['summary', 'updated_at'])
    return batch


@transaction.atomic
def apply_batch(batch, *, allow_partial=False):
    """Apply a previewed batch. Terminal: an applied batch cannot re-apply."""
    batch = InventoryImportBatch.objects.select_for_update().get(pk=batch.pk)
    if batch.status != 'preview':
        raise InventoryImportConflict(f'This import is already {batch.status}.')

    rows = list(batch.rows.select_related('matched_product').order_by('line_number'))
    error_rows = [row for row in rows if row.error]
    if error_rows and not allow_partial:
        raise InventoryImportError(
            f'{len(error_rows)} row(s) have errors. Fix the file or resubmit with '
            f'allow_partial=true to apply only the valid rows.',
            code='rows_have_errors',
        )

    product_ids = {row.matched_product_id for row in rows if not row.error}
    locked = {
        product.pk: product
        for product in Product.objects.select_for_update().filter(pk__in=product_ids)
    }

    applied = skipped = 0
    for row in rows:
        if row.error:
            skipped += 1
            continue
        product = locked.get(row.matched_product_id)
        if product is None:
            row.error = 'The product no longer exists.'
            row.save(update_fields=['error'])
            skipped += 1
            continue

        previous = product.stock_quantity
        # Absolute rows apply the reviewed count. Delta rows are re-based on
        # the locked current stock so a sale between preview and confirm is
        # not silently overwritten.
        if row.mode == 'delta':
            resulting = previous + (row.quantity or 0)
            if resulting < 0:
                row.error = 'This adjustment would make stock negative.'
                row.save(update_fields=['error'])
                skipped += 1
                continue
        else:
            resulting = row.resulting_quantity
        product.stock_quantity = resulting
        product.stock_tracking_enabled = True
        product.save(update_fields=['stock_quantity', 'stock_tracking_enabled', 'updated_at'])
        InventoryAdjustment.objects.create(
            product=product, shop=batch.shop, actor=batch.actor,
            previous_quantity=previous, quantity=resulting,
            delta=resulting - previous,
            reason=f'Import {batch.id} ({batch.source_filename})'[:200],
        )
        row.previous_quantity = previous
        row.resulting_quantity = resulting
        row.save(update_fields=['previous_quantity', 'resulting_quantity'])
        applied += 1

    batch.status = 'applied'
    batch.applied_at = timezone.now()
    batch.summary = {**batch.summary, 'applied': applied, 'skipped': skipped}
    batch.save(update_fields=['status', 'applied_at', 'summary', 'updated_at'])
    return batch


def cancel_batch(batch):
    if batch.status != 'preview':
        raise InventoryImportConflict(f'This import is already {batch.status}.')
    batch.status = 'cancelled'
    batch.save(update_fields=['status', 'updated_at'])
    return batch


TEMPLATE_CSV = (
    'barcode,name,quantity,mode\n'
    ',Example Product,10,absolute\n'
    ',Another Product,-2,delta\n'
)
