"""The OCR text parser used for scanned PDFs.

Tesseract itself is an image dependency; this pins the part that turns its
output into import rows, which is where a wrong column mapping would silently
import the wrong quantities.
"""

from django.test import TestCase

from apps.marketplace.inventory_import import _rows_from_text


class OcrTextParsingTests(TestCase):
    def test_header_maps_cells_by_position(self):
        rows = _rows_from_text(
            'barcode        name              quantity\n'
            '123456         Whey Isolate      10\n',
            'absolute', 0,
        )
        self.assertEqual(len(rows), 1)
        self.assertEqual(rows[0].barcode, '123456')
        self.assertEqual(rows[0].name, 'Whey Isolate')
        self.assertEqual(rows[0].quantity, 10)

    def test_a_mode_column_is_honoured(self):
        rows = _rows_from_text(
            'name          quantity     mode\n'
            'Creatine      2            delta\n',
            'absolute', 0,
        )
        self.assertEqual(rows[0].mode, 'delta')

    def test_text_without_a_header_yields_nothing(self):
        self.assertEqual(_rows_from_text('just some scanned noise\n', 'absolute', 0), [])

    def test_a_bad_quantity_is_reported_not_guessed(self):
        rows = _rows_from_text(
            'name          quantity\n'
            'Creatine      lots\n',
            'absolute', 0,
        )
        self.assertIn('whole number', rows[0].parse_error)
